import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Service for audio recording, TTS playback, and noise reduction (via noise gate).
class AudioService {
  // Attack/Release/Hold for smoother transition between gate states
  static const int _attackThreshold = 60; // Higher threshold for opening
  static const int _releaseThreshold = 40; // Lower threshold for closing
  static const int _holdSamples = 800; // ~50ms hold at 16kHz
  int _holdCounter = 0;

  // Attributes
  final AudioRecorder _recorder = AudioRecorder();
  final ja.AudioPlayer _ttsPlayer = ja.AudioPlayer();
  final ja.AudioPlayer _uiSoundPlayer = ja.AudioPlayer();

  bool _isInitialized = false;
  bool _noiseSuppressionEnabled = false;

  // Hysteresis Gate State
  bool _wasVoice = false;

  // File Recording
  File? _pcmFile;
  IOSink? _pcmSink;
  String? _currentRecordingPath;
  bool _isRecording = false;

  // Conversation Recording (Mic + TTS merged)
  bool _isConversationRecording = false;
  File? _conversationFile;
  IOSink? _conversationSink;
  String? _conversationRecordingPath;
  final List<Uint8List> _conversationAudioBuffer = [];

  // TTS playback queue
  final List<Uint8List> _ttsQueue = [];
  bool _isProcessingTtsQueue = false;
  double _ttsVolume = 0.8;

  // Microphone Device Selection
  List<InputDevice> _availableDevices = [];
  InputDevice? _selectedDevice;
  bool _devicesLoaded = false;
  Timer? _deviceScanTimer;

  // Callbacks
  Function(String)? onTtsPlaybackStarted;
  Function()? onTtsPlaybackCompleted;

  /// Returns whether noise suppression is currently enabled.
  bool get isNoiseSuppressionEnabled => _noiseSuppressionEnabled;
  bool get isInitialized => _isInitialized;
  double get ttsVolume => _ttsVolume;
  bool get isConversationRecording => _isConversationRecording;
  String? get conversationRecordingPath => _conversationRecordingPath;

  // Microphone device getters
  List<InputDevice> get availableDevices => _availableDevices;
  InputDevice? get selectedDevice => _selectedDevice;
  bool get devicesLoaded => _devicesLoaded;

  AudioService() {
    // Initialize automatically in background without blocking constructor
    _initInBackground();
  }

  /// Initialize AudioService in background without blocking constructor
  void _initInBackground() async {
    try {
      await init();
      debugPrint("✅ AudioService auto-initialized with microphone detection");
    } catch (e) {
      debugPrint("❌ AudioService auto-initialization failed: $e");
    }
  }

  //Methods

  /// Initializes resources and checks permission
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      // Configure TTS player for simultaneous recording + playback
      await _configureTtsAudioContext();

      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        debugPrint('AudioService: No microphone permission');
        throw Exception('Microphone permission denied');
      }

      _isInitialized = true;
      debugPrint('AudioService initialized with TTS+Recording support');

      // Start automatic microphone device scanning
      _startDeviceScanning();
    } catch (e) {
      debugPrint('AudioService init error: $e');
      rethrow;
    }
  }

  /// Configure TTS audio player to not interfere with microphone recording
  Future<void> _configureTtsAudioContext() async {
    try {
      // Configure AudioSession for simultaneous recording and playback
      final audioSession = await AudioSession.instance;
      await audioSession.configure(AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.mixWithOthers |
                AVAudioSessionCategoryOptions.allowBluetooth,
        avAudioSessionMode: AVAudioSessionMode.spokenAudio,
        avAudioSessionRouteSharingPolicy:
            AVAudioSessionRouteSharingPolicy.defaultPolicy,
        androidAudioAttributes: const AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          flags: AndroidAudioFlags.none,
          usage:
              AndroidAudioUsage.media, // Changed to media for headphone routing
        ),
        androidAudioFocusGainType:
            AndroidAudioFocusGainType.gainTransientMayDuck,
        androidWillPauseWhenDucked: false,
      ));

      debugPrint(
          'AudioService: TTS AudioContext configured for headphone output with simultaneous recording');
    } catch (e) {
      debugPrint('AudioService: Failed to configure AudioContext: $e');
    }
  }

  /// Starts a recording to a local file
  ///
  /// [path]: Path for recording
  /// [selectedDevice]: Optional selected microphone
  Future<void> startRecording({
    required String path,
    InputDevice? selectedDevice,
  }) async {
    if (!_isInitialized) await init();

    try {
      // use the headset microphone
      _loadInputDevices();
      await _recorder.start(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          device: selectedDevice ?? _selectedDevice,
        ),
        path: path,
      );
      debugPrint('Recording started: $path');
    } catch (e) {
      debugPrint('Start recording error: $e');
      rethrow;
    }
  }

  /// Stops the recording and returns the recorded file path (if available).
  Future<String?> stopRecording() async {
    try {
      final path = await _recorder.stop();
      debugPrint('Recording stopped: $path');
      return path;
    } catch (e) {
      debugPrint('Stop recording error: $e');
      return null;
    }
  }

  /// Activates/deactivates audio processing
  Future<void> setNoiseSuppression({required bool enabled}) async {
    _noiseSuppressionEnabled = enabled;
    _resetHysteresisGate();
    debugPrint('Noise suppression (Hysteresis): ${enabled ? "ON" : "OFF"}');
  }

  // ============ TTS Playback Methods ============

  /// Set TTS playback volume (0.0 - 1.0).
  void setTtsVolume(double volume) {
    _ttsVolume = volume.clamp(0.0, 1.0);
    _ttsPlayer.setVolume(_ttsVolume);
    debugPrint("AudioService: TTS volume set to $_ttsVolume");
  }

  /// Set TTS playback volume (0-100 scale).
  void setTtsVolumePercent(int volumePercent) {
    setTtsVolume(volumePercent / 100.0);
  }

  /// Queue TTS audio for playback.
  Future<void> playTtsAudio(Uint8List audioData) async {
    _ttsQueue.add(audioData);
    debugPrint("AudioService: Queued TTS audio (${audioData.length} bytes)");

    // Also add to conversation recording if active
    addTtsAudioToConversation(audioData);

    if (!_isProcessingTtsQueue) {
      _processTtsQueue();
    }
  }

  /// Process the TTS audio queue.
  Future<void> _processTtsQueue() async {
    if (_isProcessingTtsQueue) return;
    _isProcessingTtsQueue = true;

    debugPrint("AudioService: Processing ${_ttsQueue.length} TTS items");

    while (_ttsQueue.isNotEmpty) {
      final bytes = _ttsQueue.removeAt(0);

      try {
        await _ttsPlayer.stop();

        // Ensure TTS goes to headphones if available
        await _ensureHeadphoneRouting();

        await _ttsPlayer.setVolume(_ttsVolume);

        // Save to temp file for playback
        final tempDir = await getTemporaryDirectory();
        final tempFile = File(
          '${tempDir.path}/tts_audio_${DateTime.now().millisecondsSinceEpoch}.wav',
        );

        debugPrint(
          "AudioService: Saving TTS to temp file: ${tempFile.path}",
        );
        await tempFile.writeAsBytes(bytes);

        debugPrint("AudioService: Playing TTS audio via headphones...");
        onTtsPlaybackStarted?.call(tempFile.path);

        await _ttsPlayer.setFilePath(tempFile.path);
        await _ttsPlayer.play();

        // Wait for completion
        await _ttsPlayer.playerStateStream
            .firstWhere(
          (state) => state.processingState == ja.ProcessingState.completed,
        )
            .timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            debugPrint("AudioService: TTS playback timeout");
            return _ttsPlayer.playerState;
          },
        );

        debugPrint("AudioService: TTS playback completed");
        onTtsPlaybackCompleted?.call();

        // Cleanup temp file
        try {
          await tempFile.delete();
          debugPrint("🗑️ AudioService: Temp file deleted");
        } catch (e) {
          // Ignore cleanup errors
        }

        // Small pause between items
        await Future.delayed(const Duration(milliseconds: 100));
      } catch (e) {
        debugPrint("AudioService: TTS playback error: $e");
      }
    }

    _isProcessingTtsQueue = false;
    debugPrint("AudioService: TTS queue finished");
  }

  /// Ensures TTS audio is routed to headphones when available
  Future<void> _ensureHeadphoneRouting() async {
    try {
      final audioSession = await AudioSession.instance;

      // Activate the session to ensure proper routing to headphones
      await audioSession.setActive(true);

      debugPrint("AudioService: Audio session activated for headphone routing");
    } catch (e) {
      debugPrint('AudioService: Failed to configure headphone routing: $e');
    }
  }

  /// Stop TTS playback and clear queue.
  Future<void> stopTtsPlayback() async {
    _ttsQueue.clear();
    await _ttsPlayer.stop();
    _isProcessingTtsQueue = false;
    debugPrint("AudioService: TTS playback stopped");
  }

  // ============ CONVERSATION RECORDING (Mic + TTS Merged) ============

  /// Starts recording the entire conversation (microphone + TTS audio merged).
  /// The recording is saved as a WAV file.
  Future<String?> startConversationRecording() async {
    if (_isConversationRecording) {
      debugPrint('Conversation recording already in progress');
      return _conversationRecordingPath;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      _conversationRecordingPath =
          '${tempDir.path}/conversation_${DateTime.now().millisecondsSinceEpoch}.wav';

      _conversationFile = File(_conversationRecordingPath!);
      _conversationSink = _conversationFile!.openWrite();

      // Write placeholder WAV header (will be updated when recording stops)
      _conversationSink!.add(_createWavHeader(0, 16000, 1, 16));

      _conversationAudioBuffer.clear();
      _isConversationRecording = true;

      debugPrint(
          'AudioService: Conversation recording started: $_conversationRecordingPath');
      return _conversationRecordingPath;
    } catch (e) {
      debugPrint('AudioService: Failed to start conversation recording: $e');
      return null;
    }
  }

  /// Stops recording and finalizes the WAV file.
  /// Returns the path to the recorded file, or null if no recording was active.
  Future<String?> stopConversationRecording() async {
    if (!_isConversationRecording) {
      debugPrint('No conversation recording in progress');
      return null;
    }

    _isConversationRecording = false;

    try {
      // Close the sink
      await _conversationSink?.flush();
      await _conversationSink?.close();
      _conversationSink = null;

      // Calculate total data size and update WAV header
      if (_conversationFile != null && await _conversationFile!.exists()) {
        final fileSize = await _conversationFile!.length();
        final dataSize = fileSize - 44; // Subtract WAV header size

        // Update WAV header with correct size
        final raf =
            await _conversationFile!.open(mode: FileMode.writeOnlyAppend);
        await raf.setPosition(0);
        await raf.writeFrom(_createWavHeader(dataSize, 16000, 1, 16));
        await raf.close();

        debugPrint(
            'AudioService: Conversation recording stopped. File size: ${fileSize ~/ 1024} KB');
        debugPrint('   Path: $_conversationRecordingPath');
      }

      final path = _conversationRecordingPath;
      _conversationFile = null;

      return path;
    } catch (e) {
      debugPrint('AudioService: Failed to stop conversation recording: $e');
      return null;
    }
  }

  /// Adds microphone audio data to the conversation recording.
  void addMicrophoneAudioToConversation(Uint8List audioData) {
    if (!_isConversationRecording || _conversationSink == null) return;

    try {
      _conversationSink!.add(audioData);
    } catch (e) {
      debugPrint('AudioService: Failed to add mic audio to recording: $e');
    }
  }

  /// Adds TTS audio data to the conversation recording.
  void addTtsAudioToConversation(Uint8List audioData) {
    if (!_isConversationRecording || _conversationSink == null) return;

    try {
      // TTS audio may include a WAV header, strip it if present
      Uint8List rawPcm = audioData;
      if (audioData.length > 44 && _hasWavHeader(audioData)) {
        rawPcm = audioData.sublist(44);
      }
      _conversationSink!.add(rawPcm);
    } catch (e) {
      debugPrint('AudioService: Failed to add TTS audio to recording: $e');
    }
  }

  /// Checks if audio data has a WAV header.
  bool _hasWavHeader(Uint8List data) {
    if (data.length < 4) return false;
    return data[0] == 0x52 && // R
        data[1] == 0x49 && // I
        data[2] == 0x46 && // F
        data[3] == 0x46; // F
  }

  /// Creates a WAV header for the given parameters.
  Uint8List _createWavHeader(
      int dataSize, int sampleRate, int channels, int bitsPerSample) {
    final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
    final blockAlign = channels * bitsPerSample ~/ 8;
    final header = ByteData(44);

    // RIFF header
    header.setUint8(0, 0x52); // R
    header.setUint8(1, 0x49); // I
    header.setUint8(2, 0x46); // F
    header.setUint8(3, 0x46); // F
    header.setUint32(4, 36 + dataSize, Endian.little); // File size - 8
    header.setUint8(8, 0x57); // W
    header.setUint8(9, 0x41); // A
    header.setUint8(10, 0x56); // V
    header.setUint8(11, 0x45); // E

    // fmt chunk
    header.setUint8(12, 0x66); // f
    header.setUint8(13, 0x6D); // m
    header.setUint8(14, 0x74); // t
    header.setUint8(15, 0x20); // (space)
    header.setUint32(16, 16, Endian.little); // Chunk size
    header.setUint16(20, 1, Endian.little); // Audio format (PCM)
    header.setUint16(22, channels, Endian.little); // Channels
    header.setUint32(24, sampleRate, Endian.little); // Sample rate
    header.setUint32(28, byteRate, Endian.little); // Byte rate
    header.setUint16(32, blockAlign, Endian.little); // Block align
    header.setUint16(34, bitsPerSample, Endian.little); // Bits per sample

    // data chunk
    header.setUint8(36, 0x64); // d
    header.setUint8(37, 0x61); // a
    header.setUint8(38, 0x74); // t
    header.setUint8(39, 0x61); // a
    header.setUint32(40, dataSize, Endian.little); // Data size

    return header.buffer.asUint8List();
  }

  // ============ UI SOUND METHODS ============

  /// Play a UI sound from assets
  /// [assetPath] - Path to the sound asset (e.g., 'lib/apps/bablefish/assets/sounds/voice_command_sound.wav')
  Future<void> playUiSound(String assetPath) async {
    stopUiSound(forceStop: true);

    try {
      await _uiSoundPlayer.setAsset(assetPath);
      await _uiSoundPlayer.seek(Duration.zero);
      await _uiSoundPlayer.setSpeed(1.0);
      await _uiSoundPlayer.play();

      debugPrint('AudioService: UI sound played from asset: $assetPath');

      // Reset AudioPlayer after playback
      _resetAudioAfterPlayback(_uiSoundPlayer);
    } catch (e) {
      debugPrint('AudioService: Failed to play UI sound: $e');
    }
  }

  /// Stop UI sound playback
  Future<void> stopUiSound({bool forceStop = true}) async {
    if (!forceStop && _uiSoundPlayer.playing) {
      return;
    }

    try {
      await _uiSoundPlayer.stop();
      await _uiSoundPlayer.setSpeed(1.0); // Reset speed to normal
    } catch (e) {
      debugPrint('AudioService: Error stopping UI sound: $e');
    }
  }

  Future<void> _resetAudioAfterPlayback(ja.AudioPlayer player) async {
    try {
      _uiSoundPlayer.playerStateStream.listen((state) {
        if (state.processingState == ja.ProcessingState.completed) {
          _uiSoundPlayer.stop();
          _uiSoundPlayer.setSpeed(1.0); // Reset speed to normal
        }
      });
    } catch (e) {
      debugPrint('AudioService: Error resetting audio player: $e');
    }
  }

  /// Releases audio resources.
  void dispose() {
    _ttsQueue.clear();
    _ttsPlayer.dispose();
    _uiSoundPlayer.dispose();

    _recorder.dispose();
    _pcmSink?.close();

    // Clean up conversation recording
    _conversationSink?.close();
    _conversationAudioBuffer.clear();

    // Clean up device scanning timer
    _deviceScanTimer?.cancel();

    debugPrint('AudioService disposed');
  }

  // EXTENDED METHODS (for LT integration, not in the design)

  /// Applies noise reduction to an audio chunk (hysteresis gate)
  ///
  /// Used by LectureTranslatorService for real-time processing.
  /// If noise suppression is disabled, the chunk is returned unchanged.
  Uint8List noiseReduce(Uint8List audioChunk) {
    if (!_noiseSuppressionEnabled) {
      return audioChunk;
    }

    return _hysteresisGate(audioChunk);
  }

  /// Starts file recording (PCM) for parallel capture during LT session
  Future<void> startFileRecording() async {
    if (_isRecording) {
      debugPrint('Recording already active');
      return;
    }

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-')
        .substring(0, 19);

    final directory = await getApplicationDocumentsDirectory();
    _currentRecordingPath =
        '${directory.path}/recording_${timestamp}_clean.pcm';

    try {
      _pcmFile = File(_currentRecordingPath!);
      _pcmSink = _pcmFile!.openWrite();
      _isRecording = true;
      debugPrint('Recording to: $_currentRecordingPath');
    } catch (e) {
      debugPrint('File Recording Error: $e');
      _currentRecordingPath = null;
    }
  }

  /// Writes noise-reduced chunk to file
  void writeChunk(Uint8List cleanChunk) {
    if (_isRecording && _pcmSink != null) {
      _pcmSink!.add(cleanChunk);
    }
  }

  /// Stops file recording and converts PCM to WAV
  Future<String?> stopFileRecording() async {
    if (!_isRecording || _pcmSink == null || _currentRecordingPath == null) {
      return null;
    }

    _isRecording = false;

    // Close PCM file
    await _pcmSink!.flush();
    await _pcmSink!.close();
    _pcmSink = null;

    debugPrint('PCM saved: ${_currentRecordingPath!.split('/').last}');

    // Convert PCM to WAV
    try {
      final pcmData = await _pcmFile!.readAsBytes();
      final wavData = _addWavHeader(pcmData, 16000);

      final wavPath = _currentRecordingPath!.replaceAll('.pcm', '.wav');
      await File(wavPath).writeAsBytes(wavData);

      // Delete PCM
      await _pcmFile?.delete();

      debugPrint('WAV saved: ${wavPath.split('/').last}');
      _currentRecordingPath = wavPath;
      return wavPath;
    } catch (e) {
      debugPrint('WAV Conversion Error: $e');
      return null;
    }
  }

  /// List all stored recordings
  Future<List<String>> listRecordings() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .whereType<File>()
          .where((f) =>
              f.path.contains('recording') &&
              (f.path.endsWith('.wav') || f.path.endsWith('.mp3')))
          .map((f) => f.path)
          .toList();

      files.sort((a, b) => b.compareTo(a)); // Newest first
      return files;
    } catch (e) {
      debugPrint('List recordings error: $e');
      return [];
    }
  }

  /// Clean up old recordings (keep only last N)
  Future<void> cleanOldRecordings({int keepLastN = 10}) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .whereType<File>()
          .where((f) =>
              f.path.contains('recording') &&
              (f.path.endsWith('.wav') || f.path.endsWith('.mp3')))
          .toList();

      if (files.length > keepLastN) {
        files.sort(
            (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));

        for (var i = keepLastN; i < files.length; i++) {
          final filename = files[i].path.split('/').last;
          await files[i].delete();
          debugPrint('Deleted: $filename');
        }

        debugPrint('Cleaned ${files.length - keepLastN} old recordings');
      }
    } catch (e) {
      debugPrint('Cleanup error: $e');
    }
  }

  //

  /// Reset hysteresis gate state
  void _resetHysteresisGate() {
    _wasVoice = false;
    _holdCounter = 0;
  }

  /// Hysteresis gate with attack/release/hold
  ///
  /// Two thresholds reduce “flutter”:
  /// - Attack threshold (60): Higher threshold to open the gate
  /// - Release threshold (40): Lower threshold to close the gate
  /// - Hold: Gate stays open briefly after speech ends
  ///
  /// This significantly reduces crackling/popping.
  Uint8List _hysteresisGate(Uint8List audioChunk) {
    final samples = Int16List.view(audioChunk.buffer);

    // Calculate RMS (Root Mean Square) as volume indicator
    double sumSquares = 0;
    for (int i = 0; i < samples.length; i++) {
      sumSquares += samples[i] * samples[i];
    }
    final rms = sqrt(sumSquares / samples.length);

    // Determine current threshold (attack or release)
    final threshold = _wasVoice ? _releaseThreshold : _attackThreshold;

    // Gate logic
    if (rms >= threshold) {
      // Voice detected -> open gate
      _wasVoice = true;
      _holdCounter = _holdSamples; // Reset hold counter
      debugPrint(
          'Hysteresis: Voice ON (RMS: ${rms.toInt()}, threshold: $threshold)');
      return audioChunk;
    } else if (_wasVoice) {
      // Hold phase: keep gate open briefly
      if (_holdCounter > 0) {
        _holdCounter -= samples.length;
        debugPrint('Hysteresis: Hold (${_holdCounter} samples left)');
        return audioChunk;
      } else {
        // Hold elapsed -> close gate
        debugPrint(
            'Hysteresis: Voice OFF (RMS: ${rms.toInt()}, threshold: $threshold)');
        _wasVoice = false;
      }
    }

    // Gate closed -> mute
    for (int i = 0; i < samples.length; i++) {
      samples[i] = 0;
    }
    return audioChunk;
  }

  /// Adds a WAV header to PCM data
  Uint8List _addWavHeader(Uint8List pcmData, int sampleRate) {
    final int dataSize = pcmData.length;
    final int fileSize = dataSize + 36;

    final header = ByteData(44);

    // RIFF header
    header.setUint8(0, 0x52); // 'R'
    header.setUint8(1, 0x49); // 'I'
    header.setUint8(2, 0x46); // 'F'
    header.setUint8(3, 0x46); // 'F'
    header.setUint32(4, fileSize, Endian.little);

    // WAVE
    header.setUint8(8, 0x57); // 'W'
    header.setUint8(9, 0x41); // 'A'
    header.setUint8(10, 0x56); // 'V'
    header.setUint8(11, 0x45); // 'E'

    // fmt chunk
    header.setUint8(12, 0x66); // 'f'
    header.setUint8(13, 0x6D); // 'm'
    header.setUint8(14, 0x74); // 't'
    header.setUint8(15, 0x20); // ' '
    header.setUint32(16, 16, Endian.little); // fmt chunk size
    header.setUint16(20, 1, Endian.little); // PCM format
    header.setUint16(22, 1, Endian.little); // Mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    header.setUint16(32, 2, Endian.little); // Block align
    header.setUint16(34, 16, Endian.little); // Bits per sample

    // data chunk
    header.setUint8(36, 0x64); // 'd'
    header.setUint8(37, 0x61); // 'a'
    header.setUint8(38, 0x74); // 't'
    header.setUint8(39, 0x61); // 'a'
    header.setUint32(40, dataSize, Endian.little);

    final wav = Uint8List(44 + dataSize);
    wav.setRange(0, 44, header.buffer.asUint8List());
    wav.setRange(44, 44 + dataSize, pcmData);

    return wav;
  }

  // ============ MICROPHONE DEVICE SELECTION METHODS ============

  /// Start automatic scanning for microphone devices
  void _startDeviceScanning() {
    // Initial load
    _loadInputDevices();

    // Periodic scanning every 3 seconds (only when not recording)
    _deviceScanTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!_isRecording && !_isConversationRecording) {
        _loadInputDevices();
      }
    });

    debugPrint('AudioService: Started automatic microphone device scanning');
  }

  /// Load available input devices and automatically select earable/headset microphone
  Future<void> _loadInputDevices() async {
    try {
      final devices = await _recorder.listInputDevices();

      if (devices.isEmpty) {
        _availableDevices = [];
        _selectedDevice = null;
        _devicesLoaded = true;
        return;
      }

      InputDevice? headsetDevice = _findHeadsetMicrophone(devices);

      _availableDevices = devices;
      _selectedDevice = headsetDevice ?? devices.first;
      _devicesLoaded = true;
    } catch (e) {
      debugPrint("❌ AudioService: Error loading microphone devices: $e");
      _devicesLoaded = true;
    }
  }

  /// Find the first external (non-internal) microphone device
  /// This typically identifies the earable/headset microphone
  InputDevice? _findHeadsetMicrophone(List<InputDevice> devices) {
    // Keywords that indicate internal/built-in microphones
    final internalKeywords = [
      'built-in',
      'internal',
      'back',
      'bottom',
      'top',
      'phone'
    ];

    // First try to find a device that doesn't contain internal keywords
    try {
      return devices.firstWhere(
        (device) {
          final label = device.label.toLowerCase();
          return !internalKeywords.any((keyword) => label.contains(keyword));
        },
      );
    } catch (e) {
      // No external device found, return null (will use first device as fallback)
      return null;
    }
  }

  /// Manually set a specific microphone device
  void setSelectedDevice(InputDevice? device) {
    _selectedDevice = device;
    if (device != null) {
      debugPrint(
          "🎤 AudioService: Manually selected microphone: ${device.label}");
    } else {
      debugPrint("🎤 AudioService: Cleared microphone selection");
    }
  }

  /// Get the currently selected microphone device (for use by other services)
  InputDevice? getCurrentMicrophone() {
    // If initialization is still in progress, wait briefly or return null
    if (!_isInitialized) {
      debugPrint(
          'AudioService: Still initializing, returning null microphone device');
      return null;
    }

    // Ensure device scanning is active if initialization is complete but scanning never started
    if (_devicesLoaded == false && _deviceScanTimer == null) {
      debugPrint('AudioService: Device scanning not active, starting now...');
      _startDeviceScanning();
    }

    return _selectedDevice;
  }

  /// Force refresh of available microphone devices
  Future<void> refreshDevices() async {
    debugPrint("🔄 AudioService: Manually refreshing microphone devices");
    await _loadInputDevices();
  }
}
