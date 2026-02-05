import 'package:record/record.dart';

/// Service that manages the audio recording.
class AudioService {
  final AudioRecorder _audioRecorder = AudioRecorder();

  /// Starts a new Recording
  Future<void> startRecording(String path) async {
    // Prevent starting a new recording if one is already in progress.
    if (await _audioRecorder.isRecording()) return;

    if (await _audioRecorder.hasPermission()) {
      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
        ), // Use AAC for .m4a files
        path: path,
      );
      print("Local file recording STARTED at: $path");
    } else {
      print("AudioService: Microphone permission not granted.");
    }
  }

  /// Stops the current recording and returns the path to the finished file.
  Future<String?> stopRecording() async {
    if (await _audioRecorder.isRecording()) {
      // The stop() method returns the path to the completed file.
      final String? path = await _audioRecorder.stop();
      print("Local file recording STOPPED. File is at: $path");
      return path;
    }
    // Return null if no recording was active.
    return null;
  }

  /// Disposes of the recorder's resources.
  /// This should be called when the service is no longer needed.
  void dispose() {
    _audioRecorder.dispose();
  }

  //TODO record tts
}
