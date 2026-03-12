import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/model/voice_commands.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/user_settings_storage_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

// PermissionStatusProvider, PermissionRequester, and AppSettingsOpener
// are imported from audio_service.dart

/// Injectable function type for enabling/disabling wakelock.
typedef WakelockToggle = Future<void> Function();

/// Injectable function type for loading user settings.
typedef UserSettingsLoader = Future<User> Function();

/// Injectable function type for reading environment variables.
typedef EnvReader = String? Function(String key);

/// Injectable function type for making HTTP POST requests.
typedef HttpPostProvider = Future<http.Response> Function(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
});

/// Injectable function type for sending HTTP streaming requests.
typedef HttpStreamProvider = Future<http.StreamedResponse> Function(
  http.BaseRequest request,
);

/// Service for voice command recognition using KIT Lecture Translator ASR.
///
/// Provides voice command detection for:
/// - Voice commands (create room, join room)
/// - Room codes (spoken room identifiers (city names))
///
/// Uses streaming ASR with real-time keyword detection.
class VoiceCommandService {
  // Audio configuration
  static const int _kSampleRate = 16000;
  static const int _kNumChannels = 1;
  static const int _kBufferSize = 16384;
  static const double _kAudioDurationDivisor = 32000.0;

  // Keyword detection
  static const int _kMaxContextWords = 10;
  static const String _kRemovedCharactersForDetection = r'[.,?!]';

  // ASR configuration
  static const String _kLanguageCode = 'en';
  static const String _kAsrMode = 'SendUnstable';
  static const String _kErrorCorrection = 'None';

  // Control commands
  static const String _kCommandStart = 'START';
  static const String _kCommandEnd = 'END';
  static const String _kCommandInformation = 'INFORMATION';

  // Session metadata
  static const String _kSessionTypeKeywordDetection = 'keyword_detection';
  static const String _kSessionNameFlutterAsr = 'FlutterASR';

  // API endpoints
  static const String _kEndpointGetDefaultAsr = '/webapi/get_default_asr';
  static const String _kEndpointStream = '/webapi/stream';
  static const String _kEndpointAppend = '/webapi';

  // HTTP headers
  static const String _kHeaderCookie = 'Cookie';
  static const String _kHeaderContentType = 'Content-Type';
  static const String _kHeaderAccept = 'Accept';
  static const String _kContentTypeJson = 'application/json';
  static const String _kContentTypeEventStream = 'text/event-stream';

  // Environment variables
  static const String _kEnvKeyLtUrl = 'LT_URL';
  static const String _kEnvKeyLtToken = 'LT_TOKEN';

  // SSE parsing
  static const String _kSseDataPrefix = 'data:';

  static const int _kPermissionCheckIntervalMs = 500;

  late final AudioRecorder _recorder;
  final AudioService _audioService;
  bool _isInitialized = false;

  // Injectable dependencies
  final PermissionStatusProvider _permissionStatusProvider;
  final PermissionRequester _permissionRequester;
  final AppSettingsOpener _appSettingsOpener;
  final WakelockToggle _wakelockEnable;
  final WakelockToggle _wakelockDisable;
  final UserSettingsLoader _userSettingsLoader;
  final EnvReader _envReader;
  final HttpPostProvider _httpPost;
  final HttpStreamProvider _httpStream;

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

  // Context buffer for multi-word matching
  final List<String> _recentWords = [];

  // Keyword definitions
  late final List<String> _voiceCommandKeywords;
  late final List<String> _roomCodeKeywords;

  bool _isListeningForRoomCode = false;

  VoiceCommandService({
    required AudioService audioService,
    AudioRecorder? recorder,
    PermissionStatusProvider? permissionStatusProvider,
    PermissionRequester? permissionRequester,
    AppSettingsOpener? appSettingsOpener,
    WakelockToggle? wakelockEnable,
    WakelockToggle? wakelockDisable,
    UserSettingsLoader? userSettingsLoader,
    EnvReader? envReader,
    HttpPostProvider? httpPost,
    HttpStreamProvider? httpStream,
  })  : _audioService = audioService,
        _permissionStatusProvider =
            permissionStatusProvider ?? (() => Permission.microphone.status),
        _permissionRequester =
            permissionRequester ?? (() => Permission.microphone.request()),
        _appSettingsOpener = appSettingsOpener ?? openAppSettings,
        _wakelockEnable = wakelockEnable ?? WakelockPlus.enable,
        _wakelockDisable = wakelockDisable ?? WakelockPlus.disable,
        _userSettingsLoader = userSettingsLoader ??
            (() => UserSettingsStorageService().loadSettings()),
        _envReader = envReader ?? ((key) => dotenv.env[key]),
        _httpPost = httpPost ?? http.post,
        _httpStream = httpStream ??
            ((request) => http.Client().send(request)) {
    _recorder = recorder ?? AudioRecorder();
    _voiceCommandKeywords = _buildVoiceCommandKeywords();
    _roomCodeKeywords = _buildRoomCodeKeywords();

    debugPrint(
      'Loaded ${VoiceCommands.values.length} voice commands from enum',
    );
    debugPrint('Loaded ${RoomCodes.values.length} room codes from enum');

    _initInBackground();
  }

  // Public methods

  /// Initializes the voice command service and ensures microphone permissions are granted.
  ///
  /// Must be called before starting voice recognition.
  /// Automatically called during construction in the background.
  ///
  /// If microphone permissions are not granted, this method will request them
  /// and wait until they are accepted. The method will complete successfully
  /// once permissions are granted.
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      // Wait for microphone permissions to be granted
      await _waitForMicrophonePermission();

      _isInitialized = true;
      debugPrint('VoiceCommandService initialized');
    } catch (e) {
      debugPrint('VoiceCommandService init error: $e');
      rethrow;
    }
  }

  /// Starts listening for voice commands.
  ///
  /// Returns the detected voice command keyword, or null if no command was detected
  /// or if listening was cancelled.
  ///
  /// [maxTimeout]: Optional maximum listening duration. If null, listens indefinitely
  /// until a command is detected or manually cancelled.
  Future<String?> listenForVoiceCommand({
    Duration? maxTimeout,
  }) async {
    if (!_isInitialized) {
      debugPrint('VoiceCommandService: Ensuring initialization...');
      await init();
    }
    if (!_audioService.isInitialized) {
      debugPrint('AudioService: Ensuring initialization...');
      await _audioService.init();
    }

    User user = await _userSettingsLoader();

    final String? ltUrl = _envReader(_kEnvKeyLtUrl);
    final String? ltToken = user.ltToken;

    if (ltUrl == null || ltUrl.isEmpty) {
      throw Exception('LT_URL not configured in .env file');
    }

    if (ltToken == null || ltToken.isEmpty) {
      throw Exception('LT_TOKEN not configured in user Settings');
    }

    _isListeningForRoomCode = false;
    debugPrint(
      'Listening for voice commands: ${_voiceCommandKeywords.join(", ")}',
    );

    final selectedDevice = _audioService.getCurrentMicrophone();
    if (selectedDevice != null) {
      debugPrint('Using microphone: ${selectedDevice.label}');
    }

    return await _listenOnce(
      url: ltUrl,
      token: ltToken,
      selectedDevice: selectedDevice,
      maxTimeout: maxTimeout,
    );
  }

  /// Starts listening for room codes (after "join room" command).
  ///
  /// Returns the detected room code keyword, or null if no code was detected
  /// or if listening was cancelled.
  ///
  /// [maxTimeout]: Optional maximum listening duration. If null, listens indefinitely
  /// until a room code is detected or manually cancelled.
  Future<String?> listenForRoomCode({
    Duration? maxTimeout,
  }) async {
    if (!_isInitialized) {
      debugPrint('VoiceCommandService: Ensuring initialization...');
      await init();
    }
    if (!_audioService.isInitialized) {
      debugPrint('AudioService: Ensuring initialization...');
      await _audioService.init();
    }

    final String? ltUrl = _envReader(_kEnvKeyLtUrl);
    final String? ltToken = _envReader(_kEnvKeyLtToken);

    if (ltUrl == null || ltUrl.isEmpty) {
      throw Exception('LT_URL not configured in .env file');
    }

    if (ltToken == null || ltToken.isEmpty) {
      throw Exception('LT_TOKEN not configured in .env file');
    }

    _isListeningForRoomCode = true;
    debugPrint(
      'Listening for room codes: ${_roomCodeKeywords.take(5).join(", ")}...',
    );

    final selectedDevice = _audioService.getCurrentMicrophone();
    if (selectedDevice != null) {
      debugPrint('Using microphone: ${selectedDevice.label}');
    }

    return await _listenOnce(
      url: ltUrl,
      token: ltToken,
      selectedDevice: selectedDevice,
      maxTimeout: maxTimeout,
    );
  }

  /// Manually cancels ongoing voice recognition.
  ///
  /// Can be called by the UI when the user cancels listening (e.g., cancel button).
  Future<void> cancelListening() async {
    debugPrint('Manual cancel');
    await _stopListening();
  }

  /// Converts a detected keyword string to a RoomCode enum value.
  ///
  /// Returns null if the keyword doesn't match any room code.
  RoomCodes? roomCodeFromKeyword(String keyword) {
    final normalized = keyword.toLowerCase().trim();

    for (final code in RoomCodes.values) {
      if (_enumToKeyword(code) == normalized) {
        return code;
      }
    }

    return null;
  }

  /// Converts a detected keyword string to a VoiceCommand enum value.
  ///
  /// Handles aliases for commands (e.g., "create room" and "start room").
  /// Returns null if the keyword doesn't match any voice command.
  VoiceCommands? voiceCommandFromKeyword(String keyword) {
    final normalized = keyword.toLowerCase().trim();

    for (final command in VoiceCommands.values) {
      if (command.allKeywords.contains(normalized)) {
        debugPrint('Command detected: "$normalized" -> ${command.name}');
        return command;
      }
    }

    debugPrint('No voice command found for: "$normalized"');
    return null;
  }

  /// Cleans up resources and closes all streams.
  void dispose() {
    _maxTimeoutTimer?.cancel();
    _recordingSubscription?.cancel();
    _recorder.dispose();
    _sseClient?.close();
    debugPrint('VoiceCommandService disposed');
  }

  void _initInBackground() async {
    try {
      await init();
      debugPrint(
        "VoiceCommandService auto-initialized with microphone permissions",
      );
    } catch (e) {
      debugPrint("VoiceCommandService auto-initialization failed: $e");
    }
  }

  /// Starts listening and return exactly one detected command or null if no command detected or on error.
  ///
  /// [url]: KIT Lecture Translator URL
  /// [token]: Auth token for LT (from user settings)
  /// [selectedDevice]: Optional selected microphone device (null = default)
  /// [maxTimeout]: Optional maximum listening duration. If null, listens indefinitely until a command is detected or manually cancelled.
  Future<String?> _listenOnce({
    required String url,
    required String token,
    InputDevice? selectedDevice,
    Duration? maxTimeout,
  }) async {
    if (_active) {
      debugPrint('Already listening');
      return null;
    }

    await _wakelockEnable();
    debugPrint('WakeLock enabled for keyword detection');

    _baseUrl = url;
    _token = token;
    _active = true;
    _lastEndTime = 0.0;
    _buffer.clear();
    _accumulatedText = '';
    _keywordCompleter = Completer<String?>();

    try {
      await _startAsrSession();
      _listenToSse();
      await _startRecording(selectedDevice);

      if (maxTimeout != null) {
        debugPrint('Max timeout set to ${maxTimeout.inSeconds}s (safety net)');
        _maxTimeoutTimer = Timer(maxTimeout, () async {
          debugPrint('Max timeout reached - stopping without keyword');
          await _stopListening();
        });
      } else {
        debugPrint('No timeout - listening until keyword detected');
      }

      return await _keywordCompleter!.future;
    } catch (e) {
      debugPrint('ASR Keyword Error: $e');
      _active = false;
      _keywordCompleter?.complete(null);
      return null;
    } finally {
      await _wakelockDisable();
      debugPrint('WakeLock disabled after keyword detection');
    }
  }

  Future<void> _startAsrSession() async {
    final setupData = {
      'language': _kLanguageCode,
      'mt': jsonEncode([_kLanguageCode]),
      'log': 'True',
      'error_correction': _kErrorCorrection,
      'tts': '',
      'asr_prop': {'mode': _kAsrMode},
      'mt_prop': {},
      'prep_prop': {},
      'textseg_prop': {},
      'tts_prop': {},
      'lip_prop': {},
    };

    debugPrint('Starting ASR-only session (en → transcript)');
    debugPrint('Using base URL: $_baseUrl');
    debugPrint('ASR endpoint: $_baseUrl/webapi/get_default_asr');

    final response = await _httpPost(
      Uri.parse('$_baseUrl$_kEndpointGetDefaultAsr'),
      headers: {
        _kHeaderCookie: '_forward_auth=$_token',
        _kHeaderContentType: _kContentTypeJson,
      },
      body: jsonEncode(jsonEncode(setupData)),
    );

    if (response.statusCode != 200) {
      throw Exception('ASR Session failed: ${response.statusCode}');
    }

    final ids = response.body.trim().split(' ');
    _sessionId = ids[0];
    _streamId = ids[1];
    debugPrint('ASR Session: $_sessionId, Stream: $_streamId');

    await _sendControl(
      _kCommandStart,
      extra: {
        'type': _kSessionTypeKeywordDetection,
        'name': _kSessionNameFlutterAsr,
      },
    );
    await _sendControl(_kCommandInformation);
  }

  Future<void> _sendControl(
    String command, {
    Map<String, dynamic>? extra,
  }) async {
    final data = {'controll': command, ...?extra};
    await _httpPost(
      Uri.parse('$_baseUrl$_kEndpointAppend/$_sessionId/$_streamId/append'),
      headers: {
        _kHeaderCookie: '_forward_auth=$_token',
        _kHeaderContentType: _kContentTypeJson,
      },
      body: jsonEncode(jsonEncode(data)),
    );
  }

  void _listenToSse() async {
    final request = http.Request(
      'GET',
      Uri.parse('$_baseUrl$_kEndpointStream?channel=$_sessionId'),
    );
    request.headers[_kHeaderCookie] = '_forward_auth=$_token';
    request.headers[_kHeaderAccept] = _kContentTypeEventStream;

    debugPrint('Starting SSE listener for transcripts...');

    try {
      final response = await _httpStream(request);

      response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (line.trim().isEmpty) return;
          _handleSseLine(line);
        },
        onDone: () => debugPrint('SSE closed'),
        onError: (e) => debugPrint('SSE Error: $e'),
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint('SSE Connection Error: $e');
    }
  }

  void _handleSseLine(String line) {
    if (!line.startsWith(_kSseDataPrefix)) return;

    try {
      final String jsonStr = line.substring(_kSseDataPrefix.length).trim();
      if (jsonStr.isEmpty) return;

      final data = jsonDecode(jsonStr);

      if (data['seq'] != null) {
        final bool isUnstable = data['unstable'] == true;
        final String text = data['seq'] ?? '';

        if (text.isNotEmpty) {
          if (isUnstable) {
            debugPrint('ASR (unstable): $text');
          } else {
            debugPrint('ASR (stable): $text');
            _accumulatedText += ' $text';
          }

          _checkForKeywords(text);
        }
      }
    } catch (e) {
      debugPrint('SSE Parse Error: $e');
    }
  }

  void _checkForKeywords(String text) {
    final lowerText = text
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(_kRemovedCharactersForDetection), '');
    final newWords = lowerText.split(RegExp(r'\s+'));

    _recentWords.addAll(newWords);
    if (_recentWords.length > _kMaxContextWords) {
      _recentWords.removeRange(0, _recentWords.length - _kMaxContextWords);
    }

    final contextText = _recentWords.join(' ');
    debugPrint('Context buffer: $contextText');

    final keywordsToCheck =
        _isListeningForRoomCode ? _roomCodeKeywords : _voiceCommandKeywords;
    final modeDescription =
        _isListeningForRoomCode ? 'room codes' : 'voice commands';

    for (final keyword in keywordsToCheck) {
      if (contextText.contains(keyword)) {
        debugPrint(
          'Keyword detected in context: $keyword (type: $modeDescription)',
        );
        debugPrint('Full context: $contextText');

        _stopListening(detectedKeyword: keyword);
        return;
      }
    }
  }

  Future<void> _startRecording(InputDevice? selectedDevice) async {
    try {
      final stream = await _recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _kSampleRate,
          numChannels: _kNumChannels,
          device: selectedDevice,
        ),
      );

      debugPrint('ASR Recording started');

      _recordingSubscription = stream.listen((data) async {
        if (!_active) return;

        _buffer.addAll(data);

        if (_buffer.length >= _kBufferSize) {
          final chunk = Uint8List.fromList(_buffer);
          _buffer.clear();

          // Apply noise reduction before sending to ASR
          final processedChunk = _audioService.noiseReduce(chunk);
          await _sendAudioChunk(processedChunk);
        }
      });
    } catch (e) {
      debugPrint('Recording Error: $e');
    }
  }

  Future<void> _sendAudioChunk(Uint8List chunk) async {
    double duration = chunk.length / _kAudioDurationDivisor;
    double start = _lastEndTime;
    double end = start + duration;
    _lastEndTime = end;

    final data = {
      'b64_enc_pcm_s16le': base64Encode(chunk),
      'start': start,
      'end': end,
    };

    try {
      await _httpPost(
        Uri.parse('$_baseUrl$_kEndpointAppend/$_sessionId/$_streamId/append'),
        headers: {
          _kHeaderCookie: '_forward_auth=$_token',
          _kHeaderContentType: _kContentTypeJson,
        },
        body: jsonEncode(jsonEncode(data)),
      );
    } catch (e) {
      debugPrint('Audio Upload Error: $e');
    }
  }

  Future<void> _stopListening({String? detectedKeyword}) async {
    if (!_active) return;

    debugPrint('Stopping listening...');

    _maxTimeoutTimer?.cancel();
    _active = false;

    await _recordingSubscription?.cancel();
    await _recorder.stop();
    await _sendControl(_kCommandEnd);
    _sseClient?.close();

    debugPrint('ASR Listening stopped');
    debugPrint('Accumulated text: $_accumulatedText');
    debugPrint('Final context buffer: ${_recentWords.join(' ')}');

    detectedKeyword ??= _findBestKeywordMatch(_accumulatedText);

    _recentWords.clear();
    _keywordCompleter?.complete(detectedKeyword);
  }

  String? _findBestKeywordMatch(String text) {
    final lowerText = text.toLowerCase().trim();

    if (lowerText.isEmpty) {
      debugPrint('No accumulated text');
      return null;
    }

    final keywordsToCheck =
        _isListeningForRoomCode ? _roomCodeKeywords : _voiceCommandKeywords;
    final modeDescription =
        _isListeningForRoomCode ? 'room codes' : 'voice commands';

    for (final keyword in keywordsToCheck) {
      if (lowerText.contains(keyword)) {
        debugPrint(
          'Found $modeDescription keyword in accumulated text: $keyword',
        );
        return keyword;
      }
    }

    debugPrint('No $modeDescription keywords found in: $text');
    return null;
  }

  List<String> _buildVoiceCommandKeywords() {
    final keywords = VoiceCommands.getAllKeywords();
    debugPrint('Voice command keywords with aliases: $keywords');
    return keywords;
  }

  List<String> _buildRoomCodeKeywords() {
    return RoomCodes.values.map(_enumToKeyword).toList();
  }

  String _enumToKeyword<T extends Enum>(T value) {
    final name = value.name;

    final withSpaces = name
        .replaceAllMapped(
          RegExp(r'([A-Z])'),
          (match) => ' ${match.group(1)!.toLowerCase()}',
        )
        .trim();

    return withSpaces.toLowerCase();
  }

  /// Waits for microphone permission to be granted.
  ///
  /// If permission is already granted, returns immediately.
  /// If permission is not granted, requests it and waits until it's granted.
  /// This method will continuously poll until permission is granted.
  Future<void> _waitForMicrophonePermission() async {
    // First check current permission status
    var status = await _permissionStatusProvider();

    if (status.isGranted) {
      debugPrint('VoiceCommandService: Microphone permission already granted');
      return;
    }

    debugPrint(
      'VoiceCommandService: Microphone permission not granted, requesting...',
    );

    // Request permission if not granted
    if (status.isDenied) {
      status = await _permissionRequester();
    }

    // If still not granted, wait for user to grant it
    while (!status.isGranted) {
      debugPrint('VoiceCommandService: Waiting for microphone permission...');

      // Wait a bit before checking again
      await Future.delayed(
        const Duration(milliseconds: _kPermissionCheckIntervalMs),
      );

      // Check current status
      status = await _permissionStatusProvider();

      // If denied or permanently denied, request again
      if (status.isDenied) {
        status = await _permissionRequester();
      } else if (status.isPermanentlyDenied) {
        debugPrint(
          'VoiceCommandService: Permission permanently denied, directing user to settings',
        );
        await _appSettingsOpener();
        // Continue waiting even if we can't open settings
      }
    }

    debugPrint('VoiceCommandService: Microphone permission granted');
  }
}
