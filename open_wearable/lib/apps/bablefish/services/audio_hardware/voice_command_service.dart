import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';

import 'package:open_wearable/apps/bablefish/model/voice_commands.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';

/// Definition für Keyword mit Aliassen (für Multi-Word Matching)
class KeywordDefinition {
  final String canonical;
  final List<String> aliases;

  KeywordDefinition({required this.canonical, required this.aliases});
}

/// VoiceCommandService kapselt Sprachkommando-Erkennung über KIT Lecture Translator ASR.
/// Nutzt LT-ASR Engine statt flutter_voice_commands Library.
class VoiceCommandService {

  late final AudioRecorder _recorder;
  bool _isInitialized = false;
  bool _isListening = false;

  // LT-Connection
  String? _baseUrl;
  String? _token;
  String? _sessionId;
  String? _streamId;
  bool _active = false;
  double _lastEndTime = 0.0;

  StreamSubscription<List<int>>? _recordingSubscription;
  http.Client? _sseClient;
  final List<int> _buffer = [];

  Completer<String?>? _keywordCompleter;
  String _accumulatedText = '';
  Timer? _maxTimeoutTimer;

  // Context Buffer für Multi-Word Matching
  final List<String> _recentWords = [];
  static const int _maxContextWords = 10;

  // Keyword Definitions (Commands + Room Codes)
  late final List<String> _keywords;

  // ============= CONSTRUCTOR =============
  VoiceCommandService() {
    _recorder = AudioRecorder();
    _keywords = _buildKeywordsFromEnum();

    debugPrint('📚 Loaded ${_keywords.length} keywords from RoomCodes');
  }

  // ============= PUBLIC METHODS (Entwurf-kompatibel) =============

  /// Initialisiert die ASR-Engine und prüft Berechtigungen
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        debugPrint('⚠️ VoiceCommandService: No microphone permission');
        throw Exception('Microphone permission denied');
      }

      _isInitialized = true;
      debugPrint('✅ VoiceCommandService initialized');
    } catch (e) {
      debugPrint('❌ VoiceCommandService init error: $e');
      rethrow;
    }
  }

  /// Startet Listening und liefert genau ein erkanntes Kommando oder null
  ///
  /// [url]: KIT Lecture Translator URL
  /// [token]: Authentifizierungs-Token
  /// [selectedDevice]: Optional spezifisches Mikrofon
  /// [maxTimeout]: Optional Timeout (null = kein Timeout)
  Future<String?> listenOnce({
    required String url,
    required String token,
    InputDevice? selectedDevice,
    Duration? maxTimeout,
  }) async {
    if (_active) {
      debugPrint('⚠️ Already listening');
      return null;
    }

    _baseUrl = url;
    _token = token;
    _active = true;
    _lastEndTime = 0.0;
    _buffer.clear();
    _accumulatedText = '';
    _keywordCompleter = Completer<String?>();

    try {
      // 1. Starte ASR-Session (English → English, nur ASR!)
      await _startAsrSession();

      // 2. Starte SSE Listener für Transkript
      _listenToSse();

      // 3. Starte Audio Recording
      await _startRecording(selectedDevice);

      // 4. Optional: Timeout
      if (maxTimeout != null) {
        debugPrint('⏱️ Max timeout set to ${maxTimeout.inSeconds}s (safety net)');
        _maxTimeoutTimer = Timer(maxTimeout, () async {
          debugPrint('⏱️ Max timeout reached - stopping without keyword');
          await _stopListening();
        });
      } else {
        debugPrint('∞ No timeout - listening until keyword detected');
      }

      // 5. Warte auf Ergebnis
      return await _keywordCompleter!.future;
    } catch (e) {
      debugPrint('❌ ASR Keyword Error: $e');
      _active = false;
      _keywordCompleter?.complete(null);
      return null;
    }
  }

  /// Startet das Zuhören (intern)
  Future<void> startListening() async {
    _isListening = true;
  }

  /// Stoppt das Zuhören (intern)
  Future<void> stopListening() async {
    await _stopListening();
  }

  /// Manuelles Stoppen (z.B. durch Cancel-Button)
  Future<void> cancelListening() async {
    debugPrint('🛑 Manual cancel');
    await _stopListening(); // Ohne detectedKeyword → null
  }

  /// Gibt Engine-Ressourcen frei
  void dispose() {
    _maxTimeoutTimer?.cancel();
    _recordingSubscription?.cancel();
    _recorder.dispose();
    _sseClient?.close();
    debugPrint('🗑️ VoiceCommandService disposed');
  }

  // ============= PRIVATE METHODS =============

  /// Startet ASR-Session (English → English, nur ASR!)
  Future<void> _startAsrSession() async {
    final setupData = {
      'language': 'en', // Input: English
      'mt': jsonEncode({'en'}), // KEINE Übersetzung! Nur ASR
      'log': 'True',
      'errorcorrection': 'None',
      'tts': '', // KEIN TTS!
      'asrprop': {'mode': 'SendUnstable'},
      'mtprop': {},
      'prepprop': {},
      'textsegprop': {},
      'ttsprop': {},
      'lipprop': {},
    };

    debugPrint('🚀 Starting ASR-only session (en → transcript)');

    final response = await http.post(
      Uri.parse('$_baseUrl/webapi/getdefaultasr'),
      headers: {
        'Cookie': 'forwardauth=$_token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(jsonEncode(setupData)),
    );

    if (response.statusCode != 200) {
      throw Exception('ASR Session failed: ${response.statusCode}');
    }

    final ids = response.body.trim().split('\n');
    _sessionId = ids[0];
    _streamId = ids[1];

    debugPrint('✅ ASR Session: $_sessionId, Stream: $_streamId');

    await _sendControl('START', extra: {'type': 'keyworddetection', 'name': 'FlutterASR'});
    await _sendControl('INFORMATION');
  }

  /// Sendet Control Command an LT
  Future<void> _sendControl(String command, {Map<String, dynamic>? extra}) async {
    final data = {'controll': command, ...?extra};

    await http.post(
      Uri.parse('$_baseUrl/webapi/$_sessionId/$_streamId/append'),
      headers: {
        'Cookie': 'forwardauth=$_token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(jsonEncode(data)),
    );
  }

  /// SSE Listener für Transkripte
  void _listenToSse() async {
    _sseClient = http.Client();

    final request = http.Request(
      'GET',
      Uri.parse('$_baseUrl/webapi/stream?channel=$_sessionId'),
    );
    request.headers['Cookie'] = 'forwardauth=$_token';
    request.headers['Accept'] = 'text/event-stream';

    debugPrint('📡 Starting SSE listener for transcripts...');

    try {
      final response = await _sseClient!.send(request);

      response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) {
          if (line.trim().isEmpty) return;
          _handleSseLine(line);
        },
        onDone: () => debugPrint('📡 SSE closed'),
        onError: (e) => debugPrint('❌ SSE Error: $e'),
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint('❌ SSE Connection Error: $e');
    }
  }

  /// Handle SSE Line
  void _handleSseLine(String line) {
    if (!line.startsWith('data:')) return;

    try {
      final String jsonStr = line.substring(5).trim();
      if (jsonStr.isEmpty) return;

      final data = jsonDecode(jsonStr);

      // ASR-Texte verarbeiten (unstable & stable)
      if (data['seq'] != null) {
        final bool isUnstable = data['unstable'] == true;
        final String text = data['seq'] ?? '';

        if (text.isNotEmpty) {
          if (isUnstable) {
            debugPrint('💭 ASR unstable: $text');
          } else {
            debugPrint('✅ ASR stable: $text');
            _accumulatedText = text;
          }

          _checkForKeywords(text);
        }
      }
    } catch (e) {
      debugPrint('❌ SSE Parse Error: $e');
    }
  }

  /// Prüft Text auf Keywords (mit Context Buffer)
  void _checkForKeywords(String text) {
    final lowerText = text.toLowerCase().trim();
    final newWords = lowerText.split(RegExp(r'\s+')); // Split by whitespace

    _recentWords.addAll(newWords);
    if (_recentWords.length > _maxContextWords) {
      _recentWords.removeRange(0, _recentWords.length - _maxContextWords);
    }

    final contextText = _recentWords.join(' ');
    debugPrint('🔍 Context buffer: $contextText');

    // Prüfe RoomCodes Keywords
    for (final keyword in _keywords) {
      if (contextText.contains(keyword)) {
        debugPrint('🎯 Keyword detected in context: $keyword');
        debugPrint('📝 Full context: $contextText');
        _stopListening(detectedKeyword: keyword);
        return;
      }
    }
  }

  /// Startet Audio Recording
  Future<void> _startRecording(InputDevice? selectedDevice) async {
    try {
      final stream = await _recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          device: selectedDevice,
        ),
      );

      debugPrint('🎤 ASR Recording started');

      _recordingSubscription = stream.listen((data) async {
        if (!_active) return;

        _buffer.addAll(data);

        if (_buffer.length >= 16384) {
          final chunk = Uint8List.fromList(_buffer);
          _buffer.clear();
          await _sendAudioChunk(chunk);
        }
      });
    } catch (e) {
      debugPrint('❌ Recording Error: $e');
    }
  }

  /// Sendet Audio Chunk an LT
  Future<void> _sendAudioChunk(Uint8List chunk) async {
    double duration = chunk.length / 32000.0;
    double start = _lastEndTime;
    double end = start + duration;
    _lastEndTime = end;

    final data = {
      'b64enc:pcms16le': base64Encode(chunk),
      'start': start,
      'end': end,
    };

    try {
      await http.post(
        Uri.parse('$_baseUrl/webapi/$_sessionId/$_streamId/append'),
        headers: {
          'Cookie': 'forwardauth=$_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(jsonEncode(data)),
      );
    } catch (e) {
      debugPrint('❌ Audio Upload Error: $e');
    }
  }

  /// Stoppt Listening
  Future<void> _stopListening({String? detectedKeyword}) async {
    if (!_active) return;

    debugPrint('🛑 Stopping listening...');

    _maxTimeoutTimer?.cancel();
    _active = false;

    await _recordingSubscription?.cancel();
    await _recorder.stop();
    await _sendControl('END');
    _sseClient?.close();

    debugPrint('✅ ASR Listening stopped');
    debugPrint('📝 Accumulated text: $_accumulatedText');
    debugPrint('📋 Final context buffer: ${_recentWords.join(' ')}');

    // Fallback: Wenn kein Keyword während Listening erkannt wurde,
    // prüfe den gesamten akkumulierten Text
    if (detectedKeyword == null) {
      detectedKeyword = _findBestKeywordMatch(_accumulatedText);
    }

    _recentWords.clear();
    _keywordCompleter?.complete(detectedKeyword);
  }

  /// Findet bestes Keyword-Match im Text (Fallback)
  String? _findBestKeywordMatch(String text) {
    final lowerText = text.toLowerCase().trim();

    if (lowerText.isEmpty) {
      debugPrint('⚠️ No accumulated text');
      return null;
    }

    // Prüfe RoomCodes Keywords
    for (final keyword in _keywords) {
      if (lowerText.contains(keyword)) {
        debugPrint('✅ Found keyword in accumulated text: $keyword');
        return keyword;
      }
    }

    debugPrint('❌ No keywords found in text');
    return null;
  }

  /// Generiert Keywords aus RoomCodes Enum
  List<String> _buildKeywordsFromEnum() {
    return RoomCodes.values.map((code) => _enumToKeyword(code)).toList();
  }

  /// Konvertiert RoomCode Enum zu keyword string (z.B. RoomCodes.newYork → "new york")
  String _enumToKeyword(RoomCodes code) {
    final name = code.name;

    // Füge Spaces vor Großbuchstaben ein (camelCase → words)
    final withSpaces = name.replaceAllMapped(
      RegExp(r'([A-Z])'),
          (match) => ' ${match.group(1)!.toLowerCase()}',
    ).trim();

    return withSpaces.toLowerCase();
  }

  /// Findet RoomCode aus keyword string (falls benötigt)
  RoomCodes? keywordToEnum(String keyword) {
    final normalized = keyword.toLowerCase().trim();

    for (final code in RoomCodes.values) {
      if (_enumToKeyword(code) == normalized) {
        return code;
      }
    }

    return null;
  }
}
