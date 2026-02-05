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
///
/// Provides functionality for:
/// - Audio recording with microphone device selection
/// - TTS audio playback with volume control
/// - Conversation recording (merged microphone + TTS)
/// - Noise suppression using a hysteresis gate
/// - UI sound effects playback
class AudioService {
  // Noise gate thresholds
  static const int _kAttackThreshold = 60;
  static const int _kReleaseThreshold = 40;
  static const int _kHoldSamples = 800;

// Audio configuration
  static const int _kSampleRate = 16000;
  static const int _kNumChannels = 1;
  static const int _kBitsPerSample = 16;

  // TTS configuration
  static const double _kDefaultTtsVolume = 0.8;
  static const double _kMinVolume = 0.0;
  static const double _kMaxVolume = 1.0;
  static const int _kTtsTimeoutSeconds = 15;
  static const int _kTtsPauseMilliseconds = 100;
  static const double _kVolumePercentDivisor = 100.0;

  // WAV file format constants
  static const int _kWavHeaderSize = 44;
  static const int _kWavFileSizeOffset = 36;
  static const int _kWavFmtChunkSize = 16;
  static const int _kWavPcmFormat = 1;
  static const int _kWavBlockAlign = 2;

  // WAV header magic bytes
  static const int _kRiffR = 0x52;
  static const int _kRiffI = 0x49;
  static const int _kRiffF = 0x46;
  static const int _kWaveW = 0x57;
  static const int _kWaveA = 0x41;
  static const int _kWaveV = 0x56;
  static const int _kWaveE = 0x45;
  static const int _kFmtF = 0x66;
  static const int _kFmtM = 0x6D;
  static const int _kFmtT = 0x74;
  static const int _kFmtSpace = 0x20;
  static const int _kDataD = 0x64;
  static const int _kDataA = 0x61;
  static const int _kDataT = 0x74;

  // Device scanning
  static const Duration _kDeviceScanInterval = Duration(seconds: 3);

  // Internal keywords for microphone identification
  static const List<String> _kInternalMicrophoneKeywords = [
    'built-in',
    'internal',
    'back',
    'bottom',
    'top',
    'phone',
  ];

  int _holdCounter = 0;

  // Attributes
  final AudioRecorder _recorder = AudioRecorder();
  final ja.AudioPlayer _ttsPlayer = ja.AudioPlayer();
  final ja.AudioPlayer _uiSoundPlayer = ja.AudioPlayer();

  bool _isInitialized = false;
  bool _noiseSuppressionEnabled = false;

  // Hysteresis gate state
  bool _wasVoice = false;

  // File Recording
  File? _pcmFile;
  IOSink? _pcmSink;
  String? _currentRecordingPath;
  bool _isRecording = false;

  // Conversation recording (Mic + TTS merged)
  bool _isConversationRecording = false;
  File? _conversationFile;
  IOSink? _conversationSink;
  String? _conversationRecordingPath;
  final List<Uint8List> _conversationAudioBuffer = [];

  // TTS playback queue
  final List<Uint8List> _ttsQueue = [];
  bool _isProcessingTtsQueue = false;
  double _ttsVolume = _kDefaultTtsVolume;

  // Microphone Device Selection
  List<InputDevice> _availableDevices = [];
  InputDevice? _selectedDevice;
  bool _devicesLoaded = false;
  Timer? _deviceScanTimer;

  // Callbacks
  Function(String)? onTtsPlaybackStarted;
  Function()? onTtsPlaybackCompleted;


  bool get isNoiseSuppressionEnabled => _noiseSuppressionEnabled;
  bool get isInitialized => _isInitialized;
  double get ttsVolume => _ttsVolume;
  bool get isConversationRecording => _isConversationRecording;
  String? get conversationRecordingPath => _conversationRecordingPath;
  List<InputDevice> get availableDevices => _availableDevices;
  InputDevice? get selectedDevice => _selectedDevice;
  bool get devicesLoaded => _devicesLoaded;

  AudioService() {
    _initInBackground();
  }

  //Public methods

  /// Initializes audio resources and checks for microphone permissions.
  ///
  /// Must be called before using any audio functionality.
  /// Automatically called during construction in the background.
  ///
  /// Throws an Exception if microphone permissions are denied.
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      await _configureTtsAudioContext();

      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        debugPrint('AudioService: No microphone permission');
        throw Exception('Microphone permission denied');
      }

      _isInitialized = true;
      debugPrint('AudioService initialized with TTS+Recording support');

      _startDeviceScanning();
    } catch (e) {
      debugPrint('AudioService init error: $e');
      rethrow;
    }
  }

  /// Starts recording audio to a local file.
  ///
  /// [path]: File path where the recording will be saved
  /// [selectedDevice]: Optional specific microphone device to use
  Future<void> startRecording({
    required String path,
    InputDevice? selectedDevice,
  }) async {
    if (!_isInitialized) await init();

    try {
      _loadInputDevices();
      await _recorder.start(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _kSampleRate,
          numChannels: _kNumChannels,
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

  /// Stops the current recording.
  ///
  /// Returns the path to the recorded file, or null if recording failed.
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

  /// Enables or disables noise suppression using a hysteresis gate.
  ///
  /// When enabled, applies attack/release/hold logic to reduce background noise.
  Future<void> setNoiseSuppression({required bool enabled}) async {
    _noiseSuppressionEnabled = enabled;
    _resetHysteresisGate();
    debugPrint('Noise suppression (Hysteresis): ${enabled ? "ON" : "OFF"}');
  }

  /// Set TTS playback volume (0.0 - 1.0).
  void setTtsVolume(double volume) {
    _ttsVolume = volume.clamp(_kMinVolume, _kMaxVolume);
    _ttsPlayer.setVolume(_ttsVolume);
    debugPrint('AudioService: TTS volume set to $_ttsVolume');
  }

  /// Sets TTS playback volume (0-100 percentage scale).
  void setTtsVolumePercent(int volumePercent) {
    setTtsVolume(volumePercent / _kVolumePercentDivisor);
  }

  /// Queues TTS audio data for playback.
  ///
  /// Audio is played sequentially in the order it's queued.
  /// If conversation recording is active, the audio is also added to the recording.
  Future<void> playTtsAudio(Uint8List audioData) async {
    _ttsQueue.add(audioData);
    debugPrint('AudioService: Queued TTS audio (${audioData.length} bytes)');

    addTtsAudioToConversation(audioData);

    if (!_isProcessingTtsQueue) {
      _processTtsQueue();
    }
  }

  /// Stop TTS playback and clear queue.
  Future<void> stopTtsPlayback() async {
    _ttsQueue.clear();
    await _ttsPlayer.stop();
    _isProcessingTtsQueue = false;
    debugPrint("AudioService: TTS playback stopped");
  }

  /// Starts recording the entire conversation (microphone + TTS audio merged).
  ///
  /// Returns the path where the recording will be saved (wav file), or null on error.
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
      _conversationSink!.add(
        _createWavHeader(0, _kSampleRate, _kNumChannels, _kBitsPerSample),
      );

      _conversationAudioBuffer.clear();
      _isConversationRecording = true;

      debugPrint('AudioService: Conversation recording started: $_conversationRecordingPath');
      return _conversationRecordingPath;
    } catch (e) {
      debugPrint('AudioService: Failed to start conversation recording: $e');
      return null;
    }
  }

  /// Stops conversation recording and finalizes the WAV file.
  ///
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
        final dataSize = fileSize - _kWavHeaderSize; // Subtract WAV header size

        // Update WAV header with correct size
        final raf = await _conversationFile!.open(mode: FileMode.writeOnlyAppend);
        await raf.setPosition(0);
        await raf.writeFrom(
          _createWavHeader(
            dataSize,
            _kSampleRate,
            _kNumChannels,
            _kBitsPerSample,
          ),
        );
        await raf.close();

        debugPrint('AudioService: Conversation recording stopped. File size: ${fileSize ~/ 1024} KB');
        debugPrint('Path: $_conversationRecordingPath');
      }

      final path = _conversationRecordingPath;
      _conversationFile = null;

      return path;
    } catch (e) {
      debugPrint('AudioService: Failed to stop conversation recording: $e');
      return null;
    }
  }

  /// Adds microphone audio data to the active conversation.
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
      if (audioData.length > _kWavHeaderSize && _hasWavHeader(audioData)) {
        rawPcm = audioData.sublist(_kWavHeaderSize);
      }
      _conversationSink!.add(rawPcm);
    } catch (e) {
      debugPrint('AudioService: Failed to add TTS audio to recording: $e');
    }
  }

  /// Play a UI sound from assets
  ///
  /// [assetPath] - Path to the sound asset (e.g., 'lib/apps/bablefish/assets/sounds/voice_command_sound.mp3')
  Future<void> playUiSound(String assetPath) async {
    stopUiSound(forceStop: true);

    try {
      await _uiSoundPlayer.setAsset(assetPath);
      await _uiSoundPlayer.seek(Duration.zero);
      await _uiSoundPlayer.setSpeed(1.0);
      await _uiSoundPlayer.play();

      debugPrint('AudioService: UI sound played from asset: $assetPath');

      _resetAudioAfterPlayback(_uiSoundPlayer);
    } catch (e) {
      debugPrint('AudioService: Failed to play UI sound: $e');
    }
  }

  /// Stops UI sound playback.
  ///
  /// [forceStop]: If false, only stops if not currently playing
  Future<void> stopUiSound({bool forceStop = true}) async {
    if (!forceStop && _uiSoundPlayer.playing) {
      return;
    }

    try {
      await _uiSoundPlayer.stop();
      await _uiSoundPlayer.setSpeed(1.0);
    } catch (e) {
      debugPrint('AudioService: Error stopping UI sound: $e');
    }
  }

  /// Applies noise reduction to an audio chunk using a hysteresis gate.
  ///
  /// Used for real-time audio processing during streaming.
  /// If noise suppression is disabled, returns the chunk unchanged.
  Uint8List noiseReduce(Uint8List audioChunk) {
    if (!_noiseSuppressionEnabled) {
      return audioChunk;
    }

    return _hysteresisGate(audioChunk);
  }

  /// Starts file recording (PCM) for parallel capture during LT session.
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

  /// Writes a noise-reduced audio chunk to the active file recording.
  void writeChunk(Uint8List cleanChunk) {
    if (_isRecording && _pcmSink != null) {
      _pcmSink!.add(cleanChunk);
    }
  }

  /// Stops file recording and converts PCM to WAV format.
  ///
  /// Returns the path to the WAV file, or null on error.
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
      final wavData = _addWavHeader(pcmData, _kSampleRate);

      final wavPath = _currentRecordingPath!.replaceAll('.pcm', '.wav');
      await File(wavPath).writeAsBytes(wavData);

      await _pcmFile?.delete();

      debugPrint('WAV saved: ${wavPath.split('/').last}');
      _currentRecordingPath = wavPath;
      return wavPath;
    } catch (e) {
      debugPrint('WAV Conversion Error: $e');
      return null;
    }
  }

  /// Lists all stored recordings in the app's documents directory.
  ///
  /// Returns a list of file paths sorted by date (newest first).
  Future<List<String>> listRecordings() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .whereType<File>()
          .where((f) =>
      f.path.contains('recording') &&
          (f.path.endsWith('.wav') || f.path.endsWith('.mp3')),)
          .map((f) => f.path)
          .toList();

      files.sort((a, b) => b.compareTo(a));
      return files;
    } catch (e) {
      debugPrint('List recordings error: $e');
      return [];
    }
  }

  /// Deletes old recordings, keeping only the most recent ones.
  ///
  /// [keepLastN]: Number of recent recordings to keep (default: 10)
  Future<void> cleanOldRecordings({int keepLastN = 10}) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .whereType<File>()
          .where((f) =>
      f.path.contains('recording') &&
          (f.path.endsWith('.wav') || f.path.endsWith('.mp3')),)
          .toList();

      if (files.length > keepLastN) {
        files.sort(
              (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
        );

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

  /// Manually sets a specific microphone device.
  void setSelectedDevice(InputDevice? device) {
    _selectedDevice = device;
    if (device != null) {
      debugPrint(
          "AudioService: Manually selected microphone: ${device.label}",);
    } else {
      debugPrint("AudioService: Cleared microphone selection");
    }
  }

  /// Returns the currently selected microphone device.
  ///
  /// Used by other services that need to know which microphone is active.
  InputDevice? getCurrentMicrophone() {
    if (!_isInitialized) {
      debugPrint(
          'AudioService: Still initializing, returning null microphone device',);
      return null;
    }

    if (_devicesLoaded == false && _deviceScanTimer == null) {
      debugPrint('AudioService: Device scanning not active, starting now...');
      _startDeviceScanning();
    }

    return _selectedDevice;
  }

  /// Forces a refresh of available microphone devices.
  Future<void> refreshDevices() async {
    debugPrint("🔄 AudioService: Manually refreshing microphone devices");
    await _loadInputDevices();
  }

  /// Releases audio resources.
  void dispose() {
    _ttsQueue.clear();
    _ttsPlayer.dispose();
    _uiSoundPlayer.dispose();

    _recorder.dispose();
    _pcmSink?.close();

    _conversationSink?.close();
    _conversationAudioBuffer.clear();

    _deviceScanTimer?.cancel();

    debugPrint('AudioService disposed');
  }

  //Private methods

  void _initInBackground() async {
    try {
      await init();
      debugPrint("AudioService auto-initialized with microphone detection");
    } catch (e) {
      debugPrint("AudioService auto-initialization failed: $e");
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
          AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType:
          AndroidAudioFocusGainType.gainTransientMayDuck,
        androidWillPauseWhenDucked: false,
      ),);

      debugPrint('AudioService: TTS AudioContext configured for headphone output with simultaneous recording');
    } catch (e) {
      debugPrint('AudioService: Failed to configure AudioContext: $e');
    }
  }

  Future<void> _processTtsQueue() async {
    if (_isProcessingTtsQueue) return;
    _isProcessingTtsQueue = true;

    debugPrint("AudioService: Processing ${_ttsQueue.length} TTS items");

    while (_ttsQueue.isNotEmpty) {
      final bytes = _ttsQueue.removeAt(0);

      try {
        await _ttsPlayer.stop();

        await _ensureHeadphoneRouting();

        await _ttsPlayer.setVolume(_ttsVolume);

        // Save to temp file for playback
        final tempDir = await getTemporaryDirectory();
        final tempFile = File(
          '${tempDir.path}/tts_audio_${DateTime.now().millisecondsSinceEpoch}.wav',
        );

        debugPrint("AudioService: Saving TTS to temp file: ${tempFile.path}",);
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
          const Duration(seconds: _kTtsTimeoutSeconds),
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
          debugPrint("AudioService: Temp file deleted");
        } catch (e) {
          debugPrint("AudioService: Failed to delete temp file: $e");
        }

        await Future.delayed(const Duration(milliseconds: _kTtsPauseMilliseconds));
      } catch (e) {
        debugPrint("AudioService: TTS playback error: $e");
      }
    }

    _isProcessingTtsQueue = false;
    debugPrint("AudioService: TTS queue finished");
  }

  Future<void> _ensureHeadphoneRouting() async {
    try {
      final audioSession = await AudioSession.instance;
      await audioSession.setActive(true);

      debugPrint("AudioService: Audio session activated for headphone routing");
    } catch (e) {
      debugPrint('AudioService: Failed to configure headphone routing: $e');
    }
  }

  bool _hasWavHeader(Uint8List data) {
    if (data.length < 4) return false;
    return data[0] == _kRiffR &&
        data[1] == _kRiffI &&
        data[2] == _kRiffF &&
        data[3] == _kRiffF;
  }

  Uint8List _createWavHeader(
      int dataSize,
      int sampleRate,
      int channels,
      int bitsPerSample,
      ) {
    final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
    final blockAlign = channels * bitsPerSample ~/ 8;
    final header = ByteData(_kWavHeaderSize);

    header.setUint8(0, _kRiffR);
    header.setUint8(1, _kRiffI);
    header.setUint8(2, _kRiffF);
    header.setUint8(3, _kRiffF);
    header.setUint32(4, _kWavFileSizeOffset + dataSize, Endian.little);
    header.setUint8(8, _kWaveW);
    header.setUint8(9, _kWaveA);
    header.setUint8(10, _kWaveV);
    header.setUint8(11, _kWaveE);

    header.setUint8(12, _kFmtF);
    header.setUint8(13, _kFmtM);
    header.setUint8(14, _kFmtT);
    header.setUint8(15, _kFmtSpace);
    header.setUint32(16, _kWavFmtChunkSize, Endian.little);
    header.setUint16(20, _kWavPcmFormat, Endian.little);
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);

    header.setUint8(36, _kDataD);
    header.setUint8(37, _kDataA);
    header.setUint8(38, _kDataT);
    header.setUint8(39, _kDataA);
    header.setUint32(40, dataSize, Endian.little);

    return header.buffer.asUint8List();
  }


  Future<void> _resetAudioAfterPlayback(ja.AudioPlayer player) async {
    try {
      _uiSoundPlayer.playerStateStream.listen((state) {
        if (state.processingState == ja.ProcessingState.completed) {
          _uiSoundPlayer.stop();
          _uiSoundPlayer.setSpeed(1.0);
        }
      });
    } catch (e) {
      debugPrint('AudioService: Error resetting audio player: $e');
    }
  }

  void _resetHysteresisGate() {
    _wasVoice = false;
    _holdCounter = 0;
  }

  Uint8List _hysteresisGate(Uint8List audioChunk) {
    final samples = Int16List.view(audioChunk.buffer);

    // Calculate RMS (Root Mean Square) as volume indicator
    double sumSquares = 0;
    for (int i = 0; i < samples.length; i++) {
      sumSquares += samples[i] * samples[i];
    }
    final rms = sqrt(sumSquares / samples.length);

    // Determine current threshold (attack or release)
    final threshold = _wasVoice ? _kReleaseThreshold : _kAttackThreshold;

    if (rms >= threshold) {
      // Voice detected -> open gate
      _wasVoice = true;
      _holdCounter = _kHoldSamples;
      debugPrint(
          'Hysteresis: Voice ON (RMS: ${rms.toInt()}, threshold: $threshold)',);
      return audioChunk;
    } else if (_wasVoice) {
      // Hold phase: keep gate open briefly
      if (_holdCounter > 0) {
        _holdCounter -= samples.length;
        debugPrint('Hysteresis: Hold ($_holdCounter samples left)');
        return audioChunk;
      } else {
        // Hold elapsed -> close gate
        debugPrint(
            'Hysteresis: Voice OFF (RMS: ${rms.toInt()}, threshold: $threshold)',);
        _wasVoice = false;
      }
    }

    // Gate closed -> mute
    for (int i = 0; i < samples.length; i++) {
      samples[i] = 0;
    }
    return audioChunk;
  }

  Uint8List _addWavHeader(Uint8List pcmData, int sampleRate) {
    final int dataSize = pcmData.length;
    final int fileSize = dataSize + _kWavFileSizeOffset;

    final header = ByteData(_kWavHeaderSize);

    header.setUint8(0, _kRiffR);
    header.setUint8(1, _kRiffI);
    header.setUint8(2, _kRiffF);
    header.setUint8(3, _kRiffF);
    header.setUint32(4, fileSize, Endian.little);

    header.setUint8(8, _kWaveW);
    header.setUint8(9, _kWaveA);
    header.setUint8(10, _kWaveV);
    header.setUint8(11, _kWaveE);

    header.setUint8(12, _kFmtF);
    header.setUint8(13, _kFmtM);
    header.setUint8(14, _kFmtT);
    header.setUint8(15, _kFmtSpace);
    header.setUint32(16, _kWavFmtChunkSize, Endian.little);
    header.setUint16(20, _kWavPcmFormat, Endian.little);
    header.setUint16(22, _kNumChannels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * _kWavBlockAlign, Endian.little);
    header.setUint16(32, _kWavBlockAlign, Endian.little);
    header.setUint16(34, _kBitsPerSample, Endian.little);

    header.setUint8(36, _kDataD);
    header.setUint8(37, _kDataA);
    header.setUint8(38, _kDataT);
    header.setUint8(39, _kDataA);
    header.setUint32(40, dataSize, Endian.little);

    final wav = Uint8List(_kWavHeaderSize + dataSize);
    wav.setRange(0, _kWavHeaderSize, header.buffer.asUint8List());
    wav.setRange(_kWavHeaderSize, _kWavHeaderSize + dataSize, pcmData);

    return wav;
  }

  void _startDeviceScanning() {
    _loadInputDevices();

    _deviceScanTimer = Timer.periodic(_kDeviceScanInterval, (timer) {
      if (!_isRecording && !_isConversationRecording) {
        _loadInputDevices();
      }
    });

    debugPrint('AudioService: Started automatic microphone device scanning');
  }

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
      debugPrint("AudioService: Error loading microphone devices: $e");
      _devicesLoaded = true;
    }
  }

  /// Find the first external (non-internal) microphone device
  /// This typically identifies the earable/headset microphone
  InputDevice? _findHeadsetMicrophone(List<InputDevice> devices) {
    try {
      return devices.firstWhere(
            (device) {
          final label = device.label.toLowerCase();
          return !_kInternalMicrophoneKeywords.any(label.contains);
        },
      );
    } catch (e) {
      return null;
    }
  }
}
