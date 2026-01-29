import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart' as ja;
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'event_handler.dart';
import 'lt_message.dart';
import 'lt_message_list.dart';
import 'sse_client.dart';
import 'sse_handler.dart';

/// Main class for handling LT (Lecture Translator) connections.
///
/// Manages:
/// - Session creation with the LT server
/// - Audio recording and sending
/// - Receiving translations via SSE
/// - TTS audio playback
///
/// For simultaneous translation between two users:
/// - Each user creates their own LTConnection
/// - User A sends audio to their session, listens to User B's session
/// - User B sends audio to their session, listens to User A's session
class LTConnection implements SSEHandler {
  // Connection settings
  final String url;
  final String token;
  final http.Client httpClient;
  final bool localhost;

  // Session identifiers
  String? _sessionId;
  String? _streamId;

  // Audio recording
  final int bufferSize;
  final AudioRecorder _audioRecorder;
  StreamSubscription? _recordingSubscription;
  double _lastEndTime = 0.0;

  // SSE client for receiving translations (listens to partner's session)
  late SSEClient _sseClient;
  String? _partnerSessionId; // Session ID to listen to

  // State flags
  bool _keepSending = false;
  bool _paused = false;
  bool _active = false;

  // Message filtering
  String?
      _filterMessageType; // 'asr' or 'mt' - filter which messages to process

  // Track if MT messages are being received
  bool _receivingMTMessages = false;
  DateTime? _lastMTMessageTime;

  // Message storage
  final LTMessageList msgList;

  // Audio playback - ÄNDERUNG: Verwende just_audio statt audioplayers
  final ja.AudioPlayer _audioPlayer;
  final List<Uint8List> _audioQueue = [];
  bool _isProcessingQueue = false;

  // Deduplication: Track last processed message to avoid duplicates
  String? _lastProcessedText;
  int? _lastProcessedMessageId;

  // Callbacks
  Function(String)? onTextReceived;
  Function(String)? onSessionIdReceived;
  Function(bool)?
      onPartnerActivity; // Called when partner starts/stops speaking

  // Debug: Connection identifier
  String? _connectionId;

  // Getters
  String? get sessionId => _sessionId;
  String? get streamId => _streamId;
  bool get isPaused => _paused;
  bool get isActive => _active;

  // TTS volume (0.0 - 1.0)
  double _ttsVolume = 0.8;

  LTConnection({
    required this.url,
    required this.token,
    http.Client? httpClient,
    this.localhost = false,
    this.bufferSize = 16384,
    int maxMessages = 100,
    AudioRecorder? audioRecorder,
    ja.AudioPlayer? audioPlayer,
  })  : httpClient = httpClient ?? http.Client(),
        msgList = LTMessageList(maxSize: maxMessages),
        _audioRecorder = audioRecorder ?? AudioRecorder(),
        _audioPlayer = audioPlayer ?? ja.AudioPlayer() {
    _sseClient = SSEClient(
      url: url,
      localhost: localhost,
      eventHandler: _LTEventHandler(this),
    );
  }

  /// Start a translation session.
  ///
  /// [sourceLanguage] - The language being spoken (user's language)
  /// [targetLanguage] - The language to translate to (partner's language)
  /// [partnerSessionId] - Optional: Session ID to listen to for receiving translations
  Future<String> startSession({
    required Languages sourceLanguage,
    required Languages targetLanguage,
    String? partnerSessionId,
  }) async {
    _active = true;
    _keepSending = true;
    _lastEndTime = 0.0;
    _audioQueue.clear();
    _isProcessingQueue = false;
    _partnerSessionId = partnerSessionId;

    // ÄNDERUNG: Sprache-Mapping für LT API
    final sourceLangCode = _getLanguageCode(sourceLanguage);
    final targetLangCode = _getLanguageCode(targetLanguage);

    final setupData = {
      "language": sourceLangCode,
      "mt": jsonEncode([targetLangCode]),
      "log": "True",
      "error_correction": "None",
      "tts": targetLangCode,
      "asr_prop": {"mode": "SendUnstable"},
      "mt_prop": {"mode": "SendPartialAndUnstable"},
      "prep_prop": {},
      "textseg_prop": {},
      "tts_prop": {},
      "lip_prop": {},
    };

    debugPrint("🚀 LTConnection: Starting session...");
    debugPrint("   Source: $sourceLangCode, Target: $targetLangCode");
    debugPrint("   MT enabled: ${[targetLangCode]}");
    debugPrint("   TTS enabled: $targetLangCode");
    debugPrint("   Setup data: ${jsonEncode(setupData)}");

    final response = await httpClient.post(
      Uri.parse("$url/webapi/get_default_asr"),
      headers: {
        "Cookie": "_forward_auth=$token",
        "Content-Type": "application/json",
      },
      body: jsonEncode(jsonEncode(setupData)),
    );

    if (response.statusCode != 200) {
      throw Exception(
        "Session start failed (${response.statusCode}): ${response.body}",
      );
    }

    final ids = response.body.trim().split(" ");
    _sessionId = ids[0];
    _streamId = ids[1];
    debugPrint("✅ LTConnection: SessionId=$_sessionId, StreamId=$_streamId");

    // Notify about session ID
    onSessionIdReceived?.call(_sessionId!);

    // Send control commands
    await _sendControl(
      "START",
      extra: {"type": "lecture", "name": "BablefishClient"},
    );
    await _sendControl("INFORMATION");

    return _sessionId!;
  }

  /// Start listening to partner's session for receiving translations.
  void startListening(String partnerSessionId) {
    // Check if already listening to this session
    if (_partnerSessionId == partnerSessionId) {
      debugPrint(
        "⚠️ LTConnection: Already listening to session $partnerSessionId, skipping duplicate",
      );
      return;
    }

    _partnerSessionId = partnerSessionId;
    debugPrint(
      "📡 LTConnection: Listening to partner session: $partnerSessionId",
    );
    _sseClient.initSse(
      token: token,
      sessionId: partnerSessionId,
    );
  }

  /// Set message filter to only process specific message types.
  ///
  /// [filterType] - 'asr' to only process ASR messages, 'mt' to only process MT messages, null for all
  void setMessageFilter(String? filterType) {
    _filterMessageType = filterType;
    _connectionId = filterType == 'asr'
        ? 'OwnSessionListener'
        : filterType == 'mt'
            ? 'PartnerListener'
            : 'Unknown';
    debugPrint(
      "🔍 LTConnection ($_connectionId): Message filter set to: ${filterType ?? 'all'}",
    );
  }

  /// Start recording and sending audio.
  Future<void> startRecording() async {
    if (!_active) return;

    try {
      final stream = await _audioRecorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );

      debugPrint("🎤 LTConnection: Recording started");

      List<int> buffer = [];
      _recordingSubscription = stream.listen((data) async {
        if (!_active || _paused) return;

        buffer.addAll(data);

        if (buffer.length >= bufferSize) {
          final chunk = Uint8List.fromList(buffer);
          buffer.clear();
          await _sendAudioChunk(chunk);
        }
      });
    } catch (e) {
      debugPrint("❌ LTConnection: Recording error: $e");
      rethrow;
    }
  }

  Future<void> _sendAudioChunk(Uint8List chunk) async {
    if (!_keepSending || _sessionId == null || _streamId == null) return;

    double duration = chunk.length / 32000.0;
    double start = _lastEndTime;
    double end = start + duration;
    _lastEndTime = end;

    final data = {
      "b64_enc_pcm_s16le": base64Encode(chunk),
      "start": start,
      "end": end,
    };

    try {
      await httpClient.post(
        Uri.parse("$url/webapi/$_sessionId/$_streamId/append"),
        headers: {
          "Cookie": "_forward_auth=$token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(jsonEncode(data)),
      );
    } catch (e) {
      debugPrint("❌ LTConnection: Audio upload error: $e");
    }
  }

  Future<void> _sendControl(
    String command, {
    Map<String, dynamic>? extra,
  }) async {
    if (_sessionId == null || _streamId == null) return;

    final data = {"controll": command, ...?extra};
    final response = await httpClient.post(
      Uri.parse("$url/webapi/$_sessionId/$_streamId/append"),
      headers: {
        "Cookie": "_forward_auth=$token",
        "Content-Type": "application/json",
      },
      body: jsonEncode(jsonEncode(data)),
    );

    if (response.statusCode != 200) {
      debugPrint(
        "⚠️ LTConnection: Control '$command' failed: ${response.body}",
      );
    }
  }

  /// Get full conversation as string.
  String getFullConv() => msgList.toString();

  /// Get the last received message.
  LTMessage? getLastBotMsg() => msgList.getNewestMsg();

  /// Pause audio recording.
  void pauseAudio() {
    _paused = true;
    debugPrint("🔇 LTConnection: Audio paused");
  }

  /// Resume audio recording.
  void unpauseAudio() {
    _paused = false;
    debugPrint("🔊 LTConnection: Audio unpaused");
  }

  /// Set TTS playback volume (0-100).
  /// Updates volume in real-time, even during active playback.
  void setTTSVolume(int volume) {
    // Convert 0-100 to 0.0-1.0
    _ttsVolume = volume / 100.0;

    // Also update the audio player immediately for real-time volume change
    _audioPlayer.setVolume(_ttsVolume);

    debugPrint("🔊 LTConnection: TTS volume set to $_ttsVolume (real-time)");
  }

  /// End the current session.
  Future<void> endSession() async {
    debugPrint("🛑 LTConnection: Ending session...");

    _active = false;
    _keepSending = false;

    await _recordingSubscription?.cancel();
    _recordingSubscription = null;
    await _audioRecorder.stop();

    if (_sessionId != null) {
      try {
        await _sendControl("END");
      } catch (e) {
        // Ignore errors when sending END command
        // Session will be cleaned up on server side eventually
        debugPrint(
            "⚠️ LTConnection: Could not send END command (ignoring): $e");
      }
    }

    _sseClient.disconnect();
    _audioQueue.clear();

    try {
      await _audioPlayer.stop();
    } catch (e) {
      debugPrint("⚠️ LTConnection: Could not stop audio player (ignoring): $e");
    }

    _sessionId = null;
    _streamId = null;
    _partnerSessionId = null;

    debugPrint("✅ LTConnection: Session ended");
  }

  /// Run session with a system prompt (for advanced use cases).
  Future<void> runSessionWithPrompt(String systemPrompt) async {
    // ÄNDERUNG: Vereinfachte Implementierung, da systemPrompt
    // im aktuellen LT API nicht direkt unterstützt wird
    debugPrint("🚀 LTConnection: Running with prompt: $systemPrompt");
  }

  /// Dispose all resources.
  void dispose() {
    endSession();
    _audioPlayer.dispose();
    _audioRecorder.dispose();
    httpClient.close();
  }

  // === SSEHandler Implementation ===

  @override
  void onSSEConnectionOpened() {
    debugPrint("✅ LTConnection: SSE connected to partner session");
  }

  @override
  void onSSEConnectionClosed() {
    debugPrint("📡 LTConnection: SSE connection closed");
  }

  @override
  void onSSEEventReceived(String event, MessageEvent messageEvent) {
    try {
      final data = jsonDecode(messageEvent.data);
      msgList.add(data);

      final message = LTMessage(data);

      // DEBUG: Log all incoming messages
      final connId = _connectionId ?? 'Unknown';
      debugPrint(
          "📨 [$connId] Received - Sender: ${message.sender}, LinkedData: ${message.hasLinkedData}, Text: ${message.text}");

      // Detect partner speaking activity (only for partner session listener with MT filter)
      if (_filterMessageType == 'mt' && message.sender != null) {
        final senderLower = message.sender!.toLowerCase();

        // Track ASR activity - any ASR message means partner is speaking
        if (senderLower.startsWith('asr')) {
          // Check for speech segment signals
          if (message.signal == 'speech_segment_start') {
            debugPrint("🎤 [$connId] Partner started speaking (signal)");
            onPartnerActivity?.call(true);
          } else if (message.signal == 'speech_segment_end') {
            debugPrint("🎤 [$connId] Partner stopped speaking (signal)");
            onPartnerActivity?.call(false);
          } else if (message.text != null && message.text!.isNotEmpty) {
            // Any ASR text means partner is still speaking - keep indicator active
            debugPrint("🎤 [$connId] Partner speaking activity (ASR text)");
            onPartnerActivity?.call(true);
          }
        }
      }

      // TTS audio - always process BEFORE filtering
      final ttsPath = message.getTtsPath();
      if (ttsPath != null) {
        debugPrint("🎵 [$connId] TTS audio from ${message.sender}");
        debugPrint("🎵 [$connId] TTS path: $ttsPath");
        _downloadAndPlayAudio(ttsPath);

        // IMPORTANT: Only extract TTS text as translation when listening to partner session
        // (i.e., when filter is set to 'mt')
        // This prevents duplicate messages when listening to own session
        if (_filterMessageType == 'mt' &&
            message.text != null &&
            message.text!.isNotEmpty) {
          // Check if we received MT messages recently (within last 2 seconds)
          // If yes, skip TTS text to avoid duplicates
          final now = DateTime.now();
          final recentMT = _lastMTMessageTime != null &&
              now.difference(_lastMTMessageTime!).inSeconds < 2;

          if (recentMT) {
            debugPrint(
                "⏩ [$connId] Skipping TTS text (MT messages available): ${message.text}");
          } else {
            // No recent MT messages, use TTS text as fallback
            // Deduplication: Check if this text was already processed
            final messageId = data['message_id'];
            final isDuplicate = (message.text == _lastProcessedText &&
                messageId == _lastProcessedMessageId);

            if (!isDuplicate) {
              debugPrint(
                  "📝 [$connId] Using TTS text (no MT): ${message.text}");
              _lastProcessedText = message.text;
              _lastProcessedMessageId = messageId;
              onTextReceived?.call(message.text!);
            } else {
              debugPrint(
                  "⏭️ [$connId] Skipping duplicate TTS text: ${message.text}");
            }
          }
        } else if (_filterMessageType != 'mt' && message.text != null) {
          debugPrint(
              "⏩ [$connId] Skipping TTS text (filter=$_filterMessageType): ${message.text}");
        }
      }

      // Filter messages based on type if filter is set
      if (_filterMessageType != null && message.sender != null) {
        final senderLower = message.sender!.toLowerCase();

        debugPrint(
            "🔍 [$connId] Filtering - Type: $_filterMessageType, Sender: $senderLower");

        // Skip further text processing for TTS messages (already handled above)
        if (senderLower.startsWith('tts')) {
          return;
        }

        // Check if message should be filtered out
        if (_filterMessageType == 'asr' && !senderLower.startsWith('asr')) {
          // Filter is set to ASR but message is not from ASR - skip
          debugPrint("🔍 [$connId] ❌ Filtered out (not ASR): $senderLower");
          return;
        }
        if (_filterMessageType == 'mt' && !senderLower.startsWith('mt')) {
          // Filter is set to MT but message is not from MT - skip
          debugPrint("🔍 [$connId] ❌ Filtered out (not MT): $senderLower");
          return;
        }

        debugPrint("🔍 [$connId] ✅ Message passed filter");

        // Track that we received an MT message
        if (senderLower.startsWith('mt')) {
          _receivingMTMessages = true;
          _lastMTMessageTime = DateTime.now();
          debugPrint(
              "🔍 [$connId] MT message tracked at ${_lastMTMessageTime}");
        }
      }

      // Nur finale Text-Nachrichten und wichtige Events loggen
      if (message.text != null && message.text!.isNotEmpty) {
        // Send final text: either stable, or marks end of speech segment
        final isFinalMessage = !message.isUnstable || message.speechSegmentEnds;

        debugPrint(
            "🔍 [$connId] Text check - Final: $isFinalMessage, Unstable: ${message.isUnstable}");

        if (isFinalMessage) {
          debugPrint(
              "✅ [$connId] Sending final text from ${message.sender}: ${message.text}");
          onTextReceived?.call(message.text.toString());
        } else {
          debugPrint("⏩ [$connId] Skipping unstable");
        }
      }

      // Control messages
      if (message.control != null) {
        debugPrint(
          "🎛️ LTConnection: Control '${message.control}' from ${message.sender}",
        );
      }
    } catch (e, stackTrace) {
      debugPrint("❌ LTConnection: Error processing message: $e");
      debugPrint("Stack trace: $stackTrace");
    }
  }

  @override
  void onSSEError(Object error) {
    debugPrint("❌ LTConnection: SSE error: $error");
  }

  // === Audio Playback ===

  Future<void> _downloadAndPlayAudio(String path) async {
    try {
      String downloadPath = path.replaceFirst('/ltapi/', '/webapi/');
      final downloadUrl = "$url$downloadPath";
      debugPrint("⬇️ LTConnection: Downloading audio from: $downloadUrl");

      final res = await httpClient.get(
        Uri.parse(downloadUrl),
        headers: {"Cookie": "_forward_auth=$token", "Accept": "*/*"},
      );

      if (res.statusCode == 200) {
        final String base64Data = jsonDecode(res.body);
        Uint8List bytes = base64Decode(base64Data);
        debugPrint("✅ LTConnection: Audio downloaded: ${bytes.length} bytes");

        // Add WAV header if needed
        if (bytes.length >= 4 && !_hasWavHeader(bytes)) {
          bytes = _addWavHeader(bytes, 16000);
        }

        _audioQueue.add(bytes);

        if (!_isProcessingQueue) {
          _processAudioQueue();
        }

        // Don't send "Audio empfangen" to transcript - only text messages
        // onTextReceived?.call("🔊 Audio empfangen");
      }
    } catch (e) {
      debugPrint("❌ LTConnection: Audio download error: $e");
    }
  }

  bool _hasWavHeader(Uint8List bytes) {
    return bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46;
  }

  Uint8List _addWavHeader(Uint8List pcmData, int sampleRate) {
    final int dataSize = pcmData.length;
    final int fileSize = dataSize + 36;
    final header = ByteData(44);

    // RIFF header
    header.setUint8(0, 0x52); // R
    header.setUint8(1, 0x49); // I
    header.setUint8(2, 0x46); // F
    header.setUint8(3, 0x46); // F
    header.setUint32(4, fileSize, Endian.little);
    header.setUint8(8, 0x57); // W
    header.setUint8(9, 0x41); // A
    header.setUint8(10, 0x56); // V
    header.setUint8(11, 0x45); // E

    // fmt chunk
    header.setUint8(12, 0x66); // f
    header.setUint8(13, 0x6D); // m
    header.setUint8(14, 0x74); // t
    header.setUint8(15, 0x20); // (space)
    header.setUint32(16, 16, Endian.little); // Subchunk size
    header.setUint16(20, 1, Endian.little); // Audio format (PCM)
    header.setUint16(22, 1, Endian.little); // Num channels
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    header.setUint16(32, 2, Endian.little); // Block align
    header.setUint16(34, 16, Endian.little); // Bits per sample

    // data chunk
    header.setUint8(36, 0x64); // d
    header.setUint8(37, 0x61); // a
    header.setUint8(38, 0x74); // t
    header.setUint8(39, 0x61); // a
    header.setUint32(40, dataSize, Endian.little);

    final wav = Uint8List(44 + dataSize);
    wav.setRange(0, 44, header.buffer.asUint8List());
    wav.setRange(44, 44 + dataSize, pcmData);
    return wav;
  }

  Future<void> _processAudioQueue() async {
    if (_isProcessingQueue) return;
    _isProcessingQueue = true;

    debugPrint("🎵 LTConnection: Processing ${_audioQueue.length} audio items");

    while (_audioQueue.isNotEmpty && _active) {
      final bytes = _audioQueue.removeAt(0);

      try {
        await _audioPlayer.stop();
        await _audioPlayer.setVolume(_ttsVolume);

        // ÄNDERUNG: Speichere Audio als temporäre Datei statt StreamAudioSource
        // Dies vermeidet den "Cleartext HTTP traffic" Fehler
        final tempDir = await getTemporaryDirectory();
        final tempFile = File(
          '${tempDir.path}/tts_audio_${DateTime.now().millisecondsSinceEpoch}.wav',
        );

        debugPrint(
          "💾 LTConnection: Saving audio to temp file: ${tempFile.path}",
        );
        await tempFile.writeAsBytes(bytes);

        debugPrint("▶️ LTConnection: Playing from file...");
        await _audioPlayer.setFilePath(tempFile.path);
        await _audioPlayer.play();

        // Warte auf Abschluss der Wiedergabe
        await _audioPlayer.playerStateStream
            .firstWhere(
          (state) => state.processingState == ja.ProcessingState.completed,
        )
            .timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            debugPrint("⏱️ LTConnection: Playback timeout");
            return _audioPlayer.playerState;
          },
        );

        debugPrint("✅ LTConnection: Audio playback completed");

        // Lösche temporäre Datei
        try {
          await tempFile.delete();
          debugPrint("🗑️ LTConnection: Temp file deleted");
        } catch (e) {
          debugPrint("⚠️ LTConnection: Could not delete temp file: $e");
        }

        await Future.delayed(const Duration(milliseconds: 100));
      } catch (e) {
        debugPrint("❌ LTConnection: Playback error: $e");
      }
    }

    _isProcessingQueue = false;
  }

  // === Language Mapping ===

  String _getLanguageCode(Languages language) {
    // ÄNDERUNG: Mapping von app Languages enum zu LT API codes
    const mapping = {
      Languages.arabic: 'ar',
      Languages.bangla: 'bn',
      Languages.chinese: 'zh',
      Languages.danish: 'da',
      Languages.dutch: 'nl',
      Languages.english: 'en',
      Languages.filipino: 'fil',
      Languages.french: 'fr',
      Languages.german: 'de',
      Languages.greek: 'el',
      Languages.hindi: 'hi',
      Languages.italian: 'it',
      Languages.japanese: 'ja',
      Languages.korean: 'ko',
      Languages.persian: 'fa',
      Languages.portuguese: 'pt',
      Languages.russian: 'ru',
      Languages.spanish: 'es',
      Languages.tamil: 'ta',
      Languages.thai: 'th',
      Languages.turkish: 'tr',
      Languages.ukrainian: 'uk',
      Languages.vietnamese: 'vi',
    };
    return mapping[language] ?? 'en';
  }
}

/// Private EventHandler that bridges to SSEHandler.
class _LTEventHandler implements EventHandler {
  final LTConnection _connection;

  _LTEventHandler(this._connection);

  @override
  void onOpen() => _connection.onSSEConnectionOpened();

  @override
  void onClosed() => _connection.onSSEConnectionClosed();

  @override
  void onMessage(String event, MessageEvent messageEvent) =>
      _connection.onSSEEventReceived(event, messageEvent);

  @override
  void onError(Object error) => _connection.onSSEError(error);
}
