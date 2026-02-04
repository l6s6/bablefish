import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';

import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/voice_commands.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/foreground/foreground_task_service.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// VoiceCommandService kapselt Sprachkommando-Erkennung über KIT Lecture Translator ASR.
/// Nutzt LT-ASR Engine statt flutter_voice_commands Library.
class VoiceCommandService {

  late final AudioRecorder _recorder;
  final AudioService _audioService;
  final ForegroundTaskService _foregroundTaskManager;
  bool _isInitialized = false;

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

  // Keyword Definitions
  late final List<String> _voiceCommandKeywords;
  late final List<String> _roomCodeKeywords;

  // Current listening mode
  bool _isListeningForRoomCode = false;

  // ============= CONSTRUCTOR =============
  VoiceCommandService({
    required AudioService audioService,
  }) : _audioService = audioService,
       _foregroundTaskManager = ForegroundTaskService() {
    _recorder = AudioRecorder();
    _voiceCommandKeywords = _buildVoiceCommandKeywords();
    _roomCodeKeywords = _buildRoomCodeKeywords();

    debugPrint('📋 Loaded ${_voiceCommandKeywords.length} voice commands from enum');
    debugPrint('📋 Loaded ${_roomCodeKeywords.length} room codes from enum');

    // Initialize automatically in background without blocking constructor
    _initInBackground();
  }

  /// Initialize VoiceCommandService in background without blocking constructor
  void _initInBackground() async {
    try {
      await init();
      debugPrint("✅ VoiceCommandService auto-initialized with microphone permissions");
    } catch (e) {
      debugPrint("❌ VoiceCommandService auto-initialization failed: $e");
    }
  }


  /// Initialisiert die ASR-Engine und prüft Berechtigungen
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        debugPrint('VoiceCommandService: No microphone permission');
        throw Exception('Microphone permission denied');
      }

      _isInitialized = true;
      debugPrint('VoiceCommandService initialized');
    } catch (e) {
      debugPrint('VoiceCommandService init error: $e');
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
      debugPrint('Already listening');
      return null;
    }

    // WakeLock aktivieren
    await WakelockPlus.enable();
    debugPrint("🔋 WakeLock enabled for keyword detection");

    //Foreground Service starten
    //await _startForegroundService();
    debugPrint("🔔 Foreground Service für Keyword Detection gestartet");

    _baseUrl = url;
    _token = token;
    _active = true;
    _lastEndTime = 0.0;
    _buffer.clear();
    _accumulatedText = '';
    _keywordCompleter = Completer<String?>();
    // Set default listening mode if not explicitly set
    // _isListeningForRoomCode defaults to false for voice commands

    try {
      // 1. Starte ASR-Session (English → English, nur ASR!)
      await _startAsrSession();

      // 2. Starte SSE Listener für Transkript
      _listenToSse();

      // 3. Starte Audio Recording
      await _startRecording(selectedDevice);

      // 4. Optional: Timeout
      if (maxTimeout != null) {
        debugPrint('Max timeout set to ${maxTimeout.inSeconds}s (safety net)');
        _maxTimeoutTimer = Timer(maxTimeout, () async {
          debugPrint('Max timeout reached - stopping without keyword');
          await _stopListening();
        });
      } else {
        debugPrint('No timeout - listening until keyword detected');
      }

      // 5. Warte auf Ergebnis
      return await _keywordCompleter!.future;
    } catch (e) {
      debugPrint('ASR Keyword Error: $e');
      _active = false;
      _keywordCompleter?.complete(null);
      return null;
    } finally {
      // WakeLock freigeben
      await WakelockPlus.disable();
      debugPrint("🔋 WakeLock disabled after keyword detection");

      // Foreground Service stoppen
      await _stopForegroundService();
      debugPrint("🔕 Foreground Service gestoppt");
    }
  }

  /// starts listening for voice commands (create room, join room)
  Future<String?> listenForVoiceCommand({
    Duration? maxTimeout,
  }) async {
    // Ensure both services are initialized before proceeding
    if (!_isInitialized) {
      debugPrint('VoiceCommandService: Ensuring initialization...');
      await init();
    }
    if (!_audioService.isInitialized) {
      debugPrint('AudioService: Ensuring initialization...');
      await _audioService.init();
    }

    // Read credentials from .env file
    final String? ltUrl = dotenv.env['LT_URL'];
    final String? ltToken = dotenv.env['LT_TOKEN'];

    if (ltUrl == null || ltUrl.isEmpty) {
      throw Exception("LT_URL not configured in .env file");
    }

    if (ltToken == null || ltToken.isEmpty) {
      throw Exception("LT_TOKEN not configured in .env file");
    }

    _isListeningForRoomCode = false;
    debugPrint('🎤 Listening for voice commands: ${_voiceCommandKeywords.join(", ")}');

    // Get the selected microphone device from AudioService
    final selectedDevice = _audioService.getCurrentMicrophone();
    if (selectedDevice != null) {
      debugPrint('🎧 Using microphone: ${selectedDevice.label}');
    }

    return await listenOnce(
      url: ltUrl,
      token: ltToken,
      selectedDevice: selectedDevice,
      maxTimeout: maxTimeout,
    );
  }

  /// starts listening for room codes (after "join room" command)
  Future<String?> listenForRoomCode({
    Duration? maxTimeout,
  }) async {
    // Ensure both services are initialized before proceeding
    if (!_isInitialized) {
      debugPrint('VoiceCommandService: Ensuring initialization...');
      await init();
    }
    if (!_audioService.isInitialized) {
      debugPrint('AudioService: Ensuring initialization...');
      await _audioService.init();
    }

    // Read credentials from .env file
    final String? ltUrl = dotenv.env['LT_URL'];
    final String? ltToken = dotenv.env['LT_TOKEN'];

    if (ltUrl == null || ltUrl.isEmpty) {
      throw Exception("LT_URL not configured in .env file");
    }

    if (ltToken == null || ltToken.isEmpty) {
      throw Exception("LT_TOKEN not configured in .env file");
    }

    _isListeningForRoomCode = true;
    debugPrint('🏢 Listening for room codes: ${_roomCodeKeywords.take(5).join(", ")}...');

    // Get the selected microphone device from AudioService
    final selectedDevice = _audioService.getCurrentMicrophone();
    if (selectedDevice != null) {
      debugPrint('🎧 Using microphone: ${selectedDevice.label}');
    }

    return await listenOnce(
      url: ltUrl,
      token: ltToken,
      selectedDevice: selectedDevice,
      maxTimeout: maxTimeout,
    );
  }

  /// Manuelles Stoppen (z.B. durch Cancel-Button)
  Future<void> cancelListening() async {
    debugPrint('Manual cancel');
    await _stopListening(); // Ohne detectedKeyword → null
  }


  /// Gibt Engine-Ressourcen frei
  void dispose() {
    _maxTimeoutTimer?.cancel();
    _recordingSubscription?.cancel();
    _recorder.dispose();
    _sseClient?.close();
    debugPrint('VoiceCommandService disposed');
  }

  // ============= PRIVATE METHODS =============

  /// Startet ASR-Session (English → English, nur ASR!)
  Future<void> _startAsrSession() async {
    final setupData = {
      'language': 'en', // Input: English
      'mt': jsonEncode(['en']), // KEINE Übersetzung! Nur ASR - use List instead of Set
      'log': 'True',
      'error_correction': 'None', // Match working implementation key name
      'tts': '', // KEIN TTS!
      'asr_prop': {'mode': 'SendUnstable'}, // Match working implementation key name
      'mt_prop': {},
      'prep_prop': {},
      'textseg_prop': {},
      'tts_prop': {},
      'lip_prop': {},
    };

    debugPrint('🚀 Starting ASR-only session (en → transcript)');
    debugPrint('Using base URL: $_baseUrl');
    debugPrint('ASR endpoint: $_baseUrl/webapi/get_default_asr');

    final response = await http.post(
      Uri.parse("$_baseUrl/webapi/get_default_asr"),
      headers: {
        'Cookie': '_forward_auth=$_token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(jsonEncode(setupData)),
    );

    if (response.statusCode != 200) {
      throw Exception('ASR Session failed: ${response.statusCode}');
    }

    final ids = response.body.trim().split(' '); // Split by space, not newline
    _sessionId = ids[0];
    _streamId = ids[1];
    debugPrint("✅ ASR Session: $_sessionId, Stream: $_streamId");

    await _sendControl('START', extra: {'type': 'keyword_detection', 'name': 'FlutterASR'});
    await _sendControl('INFORMATION');
  }

  /// Sendet Control Command an LT
  Future<void> _sendControl(String command, {Map<String, dynamic>? extra}) async {
    final data = {'controll': command, ...?extra};
    await http.post(
      Uri.parse('$_baseUrl/webapi/$_sessionId/$_streamId/append'),
      headers: {
        'Cookie': '_forward_auth=$_token',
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
    request.headers['Cookie'] = '_forward_auth=$_token';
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
            debugPrint('📝 ASR (unstable): $text');
          } else {
            debugPrint('📝 ASR (stable): $text');
            _accumulatedText += ' $text'; // Append, don't replace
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
    debugPrint('Context buffer: $contextText');

    // Choose appropriate keyword list based on listening mode
    final keywordsToCheck = _isListeningForRoomCode ? _roomCodeKeywords : _voiceCommandKeywords;
    final modeDescription = _isListeningForRoomCode ? 'room codes' : 'voice commands';

    // check keywords
    for (final keyword in keywordsToCheck) {
      if (contextText.contains(keyword)) {
        debugPrint('Keyword detected in context: $keyword (type: $modeDescription)');
        debugPrint('Full context: $contextText');

        //stop on first detected keyword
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

        if (data.isNotEmpty && _buffer.isEmpty) {
          debugPrint('🎵 First audio data received: ${data.length} bytes - microphone working!');
        }

        _buffer.addAll(data);

        if (_buffer.length >= 16384) {
          final chunk = Uint8List.fromList(_buffer);
          _buffer.clear();
          debugPrint('📤 Sending audio chunk: ${chunk.length} bytes');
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
      "b64_enc_pcm_s16le": base64Encode(chunk),
      "start": start,
      "end": end,
    };

    try {
      await http.post(
        Uri.parse('$_baseUrl/webapi/$_sessionId/$_streamId/append'),
        headers: {
          'Cookie': '_forward_auth=$_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(jsonEncode(data)),
      );
      debugPrint('✅ Audio chunk uploaded: ${chunk.length} bytes');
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
      debugPrint('❌ No accumulated text');
      return null;
    }

    // Choose appropriate keyword list based on listening mode
    final keywordsToCheck = _isListeningForRoomCode ? _roomCodeKeywords : _voiceCommandKeywords;
    final modeDescription = _isListeningForRoomCode ? 'room codes' : 'voice commands';

    // Prüfe Keywords
    for (final keyword in keywordsToCheck) {
      if (lowerText.contains(keyword)) {
        debugPrint('✅ Found $modeDescription keyword in accumulated text: $keyword');
        return keyword;
      }
    }

    debugPrint('❌ No $modeDescription keywords found in: $text');
    return null;
  }

  /// Generiert Keywords aus VoiceCommands Enum
  List<String> _buildVoiceCommandKeywords() {
    return VoiceCommands.values.map((command) => _voiceCommandToKeyword(command)).toList();
  }

  /// Generiert Keywords aus RoomCodes Enum
  List<String> _buildRoomCodeKeywords() {
    return RoomCodes.values.map((code) => _enumToKeyword(code)).toList();
  }

  /// Konvertiert VoiceCommands Enum zu keyword string
  String _voiceCommandToKeyword(VoiceCommands command) {
    switch (command) {
      case VoiceCommands.createRoom:
        return 'create room';
      case VoiceCommands.joinRoom:
        return 'join room';
    }
  }

  /// Konvertiert RoomCode Enum zu keyword string (z.B. RoomCodes.newYork → "new york")
  String _enumToKeyword<T extends Enum>(T value) {
    final name = value.name;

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

  /// Findet VoiceCommand aus keyword string
  VoiceCommands? keywordToVoiceCommand(String keyword) {
    final normalized = keyword.toLowerCase().trim();

    for (final command in VoiceCommands.values) {
      if (_enumToKeyword(command) == normalized) {
        return command;
      }
    }

    return null;
  }

  Future<void> _startForegroundService() async {
    final success = await _foregroundTaskManager.startService(
      title: 'Voice commands active',
      description: 'Detecting voice command...',
    );

    if (success) {
      debugPrint("✅ Foreground Service started");
    } else {
      debugPrint("❌ Foreground Service start failed");
    }
  }

  Future<void> _stopForegroundService() async {
    final success = await _foregroundTaskManager.stopService();

    if (success) {
      debugPrint("🛑 Foreground Service stopped");
    } else {
      debugPrint("⚠️ Foreground Service could not be stopped");
    }
  }
}

