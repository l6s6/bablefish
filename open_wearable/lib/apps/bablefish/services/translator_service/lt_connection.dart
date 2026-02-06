import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';
import 'package:record/record.dart';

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
/// - TTS audio download and forwarding
///
/// For simultaneous translation between two users:
/// - Each user creates their own LTConnection
/// - User A sends audio to their session, listens to User B's session
/// - User B sends audio to their session, listens to User A's session
class LTConnection implements SSEHandler {
  static const int _kDefaultBufferSize = 16384;
  static const int _kMaxMessages = 100;
  static const int _kSampleSize = 16000;

  final String url;
  final String token;
  final http.Client httpClient;
  final bool localhost;

  String? _sessionId;
  String? _streamId;

  final int bufferSize;
  final AudioRecorder _audioRecorder;
  final AudioService? _audioService;
  StreamSubscription? _recordingSubscription;
  double _lastEndTime = 0.0;

  late SSEClient _sseClient;
  String? _partnerSessionId;

  bool _keepSending = false;
  bool _paused = false;
  bool _active = false;

  String?
      _filterMessageType; // 'asr' or 'mt' - filter which messages to process

  DateTime? _lastMTMessageTime;

  final LTMessageList msgList;

  String? _lastProcessedText;
  int? _lastProcessedMessageId;

  Function(String)? onTextReceived;
  Function(String)? onSessionIdReceived;
  Function(bool)? onPartnerActivity;
  Function(Uint8List)? onTtsAudioReceived;
  Function(Uint8List)? onMicrophoneAudioSent;

  String? _connectionId;

  String? get sessionId => _sessionId;
  String? get streamId => _streamId;
  bool get isPaused => _paused;
  bool get isActive => _active;

  LTConnection({
    required this.url,
    required this.token,
    http.Client? httpClient,
    this.localhost = false,
    this.bufferSize = _kDefaultBufferSize,
    int maxMessages = _kMaxMessages,
    AudioRecorder? audioRecorder,
    AudioService? audioService,
  })  : httpClient = httpClient ?? http.Client(),
        msgList = LTMessageList(maxSize: maxMessages),
        _audioRecorder = audioRecorder ?? AudioRecorder(),
        _audioService = audioService {
    _sseClient = SSEClient(
      url: url,
      localhost: localhost,
      eventHandler: this,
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
    _partnerSessionId = partnerSessionId;

    final sourceLangCode = sourceLanguage.languageCode;
    final targetLangCode = targetLanguage.languageCode;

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

    debugPrint("   LTConnection: Starting session...");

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
        "Session start failed (${response.statusCode}): ${response.reasonPhrase}",
      );
    }

    final ids = response.body.trim().split(" ");
    _sessionId = ids[0];
    _streamId = ids[1];
    debugPrint("LTConnection: SessionId=$_sessionId, StreamId=$_streamId");

    onSessionIdReceived?.call(_sessionId!);

    await _sendControl(
      "START",
      extra: {"type": "lecture", "name": "BablefishClient"},
    );
    await _sendControl("INFORMATION");

    return _sessionId!;
  }

  /// Start listening to partner's session for receiving translations.
  void startListening(String partnerSessionId) {
    if (_partnerSessionId == partnerSessionId) {
      return;
    }

    _partnerSessionId = partnerSessionId;
    debugPrint(
      "LTConnection: Listening to partner session: $partnerSessionId",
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
  }

  /// Start recording and sending audio.
  Future<void> startRecording(InputDevice? microphone) async {
    if (microphone == null) {
      print("LTConnection: No microphone available, cannot start recording");
      return;
    } else {
      print("LTConnection: Starting recording with microphone: $microphone");
    }
    if (!_active) return;

    try {
      final stream = await _audioRecorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _kSampleSize,
          numChannels: 1,
          device: microphone,
        ),
      );

      List<int> buffer = [];
      _recordingSubscription = stream.listen((data) async {
        if (!_active || _paused) return;

        buffer.addAll(data);

        if (buffer.length >= bufferSize) {
          final chunk = Uint8List.fromList(buffer);
          buffer.clear();

          // Apply noise reduction
          final processedChunk = _audioService?.noiseReduce(chunk) ?? chunk;
          await _sendAudioChunk(processedChunk);
        }
      });
    } catch (e) {
      print("LTConnection: Recording error: $e");
      rethrow;
    }
  }

  Future<void> _sendAudioChunk(Uint8List chunk) async {
    if (!_keepSending || _sessionId == null || _streamId == null) return;

    // Forward mic audio for conversation recording
    onMicrophoneAudioSent?.call(chunk);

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
      print("LTConnection: Audio upload error: $e");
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
      print(
        "LTConnection: Control '$command' failed: ${response.body}",
      );
    }
  }

  void pauseAudio() {
    _paused = true;
  }

  void unpauseAudio() {
    _paused = false;
  }

  Future<void> endSession() async {
    debugPrint("LTConnection: Ending session...");

    _active = false;
    _keepSending = false;

    await _recordingSubscription?.cancel();
    _recordingSubscription = null;
    await _audioRecorder.stop();

    if (_sessionId != null) {
      try {
        await _sendControl("END");
      } catch (e) {
        print(
          "LTConnection: Could not send END command (ignoring): $e",
        );
      }
    }

    _sseClient.disconnect();

    _sessionId = null;
    _streamId = null;
    _partnerSessionId = null;

    debugPrint("LTConnection: Session ended");
  }

  void dispose() {
    endSession();
    _audioRecorder.dispose();
    httpClient.close();
  }

  @override
  void onSSEConnectionOpened() {
    debugPrint("LTConnection: SSE connected to partner session");
  }

  @override
  void onSSEConnectionClosed() {
    debugPrint("LTConnection: SSE connection closed");
  }

  @override
  void onSSEEventReceived(String event, MessageEvent messageEvent) {
    try {
      final data = jsonDecode(messageEvent.data);
      msgList.add(data);

      final message = LTMessage(data);

      final connId = _connectionId ?? 'Unknown';

      // Detect partner speaking activity (only for partner session listener with MT filter)
      if (_filterMessageType == 'mt' && message.sender != null) {
        final senderLower = message.sender!.toLowerCase();

        if (senderLower.startsWith('asr')) {
          if (message.signal == 'speech_segment_start') {
            onPartnerActivity?.call(true);
          } else if (message.signal == 'speech_segment_end') {
            onPartnerActivity?.call(false);
          } else if (message.text != null && message.text!.isNotEmpty) {
            onPartnerActivity?.call(true);
          }
        }
      }

      final ttsPath = message.getTtsPath();
      if (ttsPath != null) {
        _downloadAndForwardAudio(ttsPath);

        if (_filterMessageType == 'mt' &&
            message.text != null &&
            message.text!.isNotEmpty) {
          final now = DateTime.now();
          final recentMT = _lastMTMessageTime != null &&
              now.difference(_lastMTMessageTime!).inSeconds < 2;

          if (!recentMT) {
            final messageId = data['message_id'];
            final isDuplicate = (message.text == _lastProcessedText &&
                messageId == _lastProcessedMessageId);

            if (!isDuplicate) {
              debugPrint(
                "[$connId] Using TTS text (no MT): ${message.text}",
              );
              _lastProcessedText = message.text;
              _lastProcessedMessageId = messageId;
              onTextReceived?.call(message.text!);
            } else {
              debugPrint(
                "[$connId] Skipping duplicate TTS text: ${message.text}",
              );
            }
          }
        } else if (_filterMessageType != 'mt' && message.text != null) {
          debugPrint(
            "[$connId] Skipping TTS text (filter=$_filterMessageType): ${message.text}",
          );
        }
      }

      // Filter messages based on type if filter is set
      if (_filterMessageType != null && message.sender != null) {
        final senderLower = message.sender!.toLowerCase();

        if (senderLower.startsWith('tts')) {
          return;
        }

        if ((_filterMessageType == 'asr' && !senderLower.startsWith('asr')) ||
            (_filterMessageType == 'mt' && !senderLower.startsWith('mt'))) {
          return;
        }

        if (senderLower.startsWith('mt')) {
          _lastMTMessageTime = DateTime.now();
        }
      }

      if (message.text != null && message.text!.isNotEmpty) {
        final isFinalMessage = !message.isUnstable || message.speechSegmentEnds;

        if (isFinalMessage) {
          onTextReceived?.call(message.text.toString());
        } else {
          print("[$connId] Skipping unstable");
        }
      }
    } catch (e) {
      print("LTConnection: Error processing message: $e");
    }
  }

  @override
  void onSSEError(Object error) {
    debugPrint("LTConnection: SSE error: $error");
  }

  Future<void> _downloadAndForwardAudio(String path) async {
    try {
      String downloadPath = path.replaceFirst('/ltapi/', '/webapi/');
      final downloadUrl = "$url$downloadPath";

      final res = await httpClient.get(
        Uri.parse(downloadUrl),
        headers: {"Cookie": "_forward_auth=$token", "Accept": "*/*"},
      );

      if (res.statusCode == 200) {
        final String base64Data = jsonDecode(res.body);
        Uint8List bytes = base64Decode(base64Data);

        if (bytes.length >= 4 && !_hasWavHeader(bytes)) {
          bytes = _addWavHeader(bytes, _kSampleSize);
        }

        // Forward audio data via callback
        onTtsAudioReceived?.call(bytes);
      }
    } catch (e) {
      print("LTConnection: Audio download error: $e");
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
    header.setUint8(0, 0x52);
    header.setUint8(1, 0x49);
    header.setUint8(2, 0x46);
    header.setUint8(3, 0x46);
    header.setUint32(4, fileSize, Endian.little);
    header.setUint8(8, 0x57);
    header.setUint8(9, 0x41);
    header.setUint8(10, 0x56);
    header.setUint8(11, 0x45);

    // fmt chunk
    header.setUint8(12, 0x66);
    header.setUint8(13, 0x6D);
    header.setUint8(14, 0x74);
    header.setUint8(15, 0x20);
    header.setUint32(16, 16, Endian.little); // Subchunk size
    header.setUint16(20, 1, Endian.little); // Audio format (PCM)
    header.setUint16(22, 1, Endian.little); // Num channels
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    header.setUint16(32, 2, Endian.little); // Block align
    header.setUint16(34, 16, Endian.little); // Bits per sample

    // data chunk
    header.setUint8(36, 0x64);
    header.setUint8(37, 0x61);
    header.setUint8(38, 0x74);
    header.setUint8(39, 0x61);
    header.setUint32(40, dataSize, Endian.little);

    final wav = Uint8List(44 + dataSize);
    wav.setRange(0, 44, header.buffer.asUint8List());
    wav.setRange(44, 44 + dataSize, pcmData);
    return wav;
  }
}
