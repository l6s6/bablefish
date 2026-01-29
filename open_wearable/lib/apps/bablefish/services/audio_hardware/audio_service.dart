import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path_provider/path_provider.dart';

/// Service for audio recording and TTS playback.
class AudioService {
  final FlutterSoundRecorder _recorder = FlutterSoundRecorder();
  final FlutterSoundPlayer _player = FlutterSoundPlayer();
  final ja.AudioPlayer _ttsPlayer = ja.AudioPlayer();

  bool _isInitialized = false;
  bool _noiseSuppressionEnabled = true;

  // TTS playback queue
  final List<Uint8List> _ttsQueue = [];
  bool _isProcessingTtsQueue = false;
  double _ttsVolume = 0.8;

  // Callbacks
  Function(String)? onTtsPlaybackStarted;
  Function()? onTtsPlaybackCompleted;

  // Constructor
  AudioService();

  /// Returns whether noise suppression is currently enabled.
  bool get isNoiseSuppressionEnabled => _noiseSuppressionEnabled;
  bool get isInitialized => _isInitialized;
  double get ttsVolume => _ttsVolume;

  /// Initializes audio resources and checks permissions.
  Future<void> init() async {
    if (_isInitialized) return;
    // TODO: Implement initialization (permissions, open recorder, etc.)
    _isInitialized = true;
  }

  /// Starts a local recording and writes it to the given file path.
  Future<void> startRecording(String path) async {
    // TODO: Implement start recording to `path`
  }

  /// Stops the recording and returns the recorded file path (if available).
  Future<String?> stopRecording() async {
    // TODO: Implement stop recording and return the path (or null)
    return null;
  }

  /// Enables/disables optional audio preprocessing (e.g., noise suppression).
  Future<void> setNoiseSuppression(bool enabled) async {
    _noiseSuppressionEnabled = enabled;
  }

  // ============ TTS Playback Methods ============

  /// Set TTS playback volume (0.0 - 1.0).
  void setTtsVolume(double volume) {
    _ttsVolume = volume.clamp(0.0, 1.0);
    _ttsPlayer.setVolume(_ttsVolume);
    debugPrint("🔊 AudioService: TTS volume set to $_ttsVolume");
  }

  /// Set TTS playback volume (0-100 scale).
  void setTtsVolumePercent(int volumePercent) {
    setTtsVolume(volumePercent / 100.0);
  }

  /// Queue TTS audio for playback.
  Future<void> playTtsAudio(Uint8List audioData) async {
    _ttsQueue.add(audioData);
    debugPrint("🎵 AudioService: Queued TTS audio (${audioData.length} bytes)");

    if (!_isProcessingTtsQueue) {
      _processTtsQueue();
    }
  }

  /// Process the TTS audio queue.
  Future<void> _processTtsQueue() async {
    if (_isProcessingTtsQueue) return;
    _isProcessingTtsQueue = true;

    debugPrint("🎵 AudioService: Processing ${_ttsQueue.length} TTS items");

    while (_ttsQueue.isNotEmpty) {
      final bytes = _ttsQueue.removeAt(0);

      try {
        await _ttsPlayer.stop();
        await _ttsPlayer.setVolume(_ttsVolume);

        // Save to temp file for playback
        final tempDir = await getTemporaryDirectory();
        final tempFile = File(
          '${tempDir.path}/tts_audio_${DateTime.now().millisecondsSinceEpoch}.wav',
        );

        debugPrint(
            "💾 AudioService: Saving TTS to temp file: ${tempFile.path}");
        await tempFile.writeAsBytes(bytes);

        debugPrint("▶️ AudioService: Playing TTS audio...");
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
            debugPrint("⏱️ AudioService: TTS playback timeout");
            return _ttsPlayer.playerState;
          },
        );

        debugPrint("✅ AudioService: TTS playback completed");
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
        debugPrint("❌ AudioService: TTS playback error: $e");
      }
    }

    _isProcessingTtsQueue = false;
    debugPrint("✅ AudioService: TTS queue finished");
  }

  /// Stop TTS playback and clear queue.
  Future<void> stopTtsPlayback() async {
    _ttsQueue.clear();
    await _ttsPlayer.stop();
    _isProcessingTtsQueue = false;
    debugPrint("🛑 AudioService: TTS playback stopped");
  }

  /// Releases audio resources.
  void dispose() {
    _ttsQueue.clear();
    _ttsPlayer.dispose();
    // TODO: Implement cleanup (stop recorder, close recorder, dispose)
  }
}
