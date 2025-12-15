import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Service that manages the audio recording.
class AudioService {
  final AudioRecorder _audioRecorder = AudioRecorder();
  String? _activeRecordingPath;

  String? get activeRecordingPath => _activeRecordingPath;

  /// Starts a new Recording
  Future<String?> startRecording() async {
    if (await _audioRecorder.hasPermission()) {
      final directory = await getApplicationDocumentsDirectory();
      final fileName =
          'bablefish_recording_${DateTime.now().millisecondsSinceEpoch}.m4a';
      _activeRecordingPath = '${directory.path}/$fileName';

      RecordConfig config = RecordConfig(encoder: AudioEncoder.aacLc);

      // Start recording
      await _audioRecorder.start(
        path: _activeRecordingPath!,
        config,
      );

      print('Started recording: $_activeRecordingPath');
      return _activeRecordingPath;
    } else {
      print("Keine Berechtigung zur Audioaufnahme.");
      // TODO :In einer echten App würdest du hier den Nutzer um Berechtigung bitten.
      return null;
    }
  }

  /// Stops the current recording
  Future<String?> stopRecording() async {
    if (await _audioRecorder.isRecording()) {
      await _audioRecorder.stop();
      print('Stopped Recording: $_activeRecordingPath');
      final finishedPath = _activeRecordingPath;
      _activeRecordingPath = null; // Setze den Pfad zurück.
      return finishedPath;
    }
    return null;
  }

  /// Checks if a recording is currently active
  Future<bool> isRecording() async {
    return _audioRecorder.isRecording();
  }

// TODO: Implementiere hier die Logik für die TTS-Aufnahme.
// Das ist komplexer, da du den TTS-Audio-Stream "abfangen" und mit
// dem Mikrofon-Stream mischen müsstest. Für den Anfang fokussieren wir uns
// auf die Mikrofonaufnahme.
}
