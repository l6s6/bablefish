import 'package:flutter_sound/flutter_sound.dart';


class AudioService {
  final FlutterSoundRecorder _recorder = FlutterSoundRecorder();

  final FlutterSoundPlayer _player = FlutterSoundPlayer();

  bool _isInitialized = false;
  bool _noiseSuppressionEnabled = true;

  // Constructor
  AudioService();

  /// Returns whether noise suppression is currently enabled.
  bool get isNoiseSuppressionEnabled => _noiseSuppressionEnabled;

  /// Initializes audio resources and checks permissions.
  Future<void> init() async {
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


  /// Releases audio resources.
  void dispose() {
    // TODO: Implement cleanup (stop recorder, close recorder, dispose)
  }
}
