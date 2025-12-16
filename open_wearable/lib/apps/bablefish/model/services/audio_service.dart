import 'package:record/record.dart';

/// Ein dedizierter Service NUR für die Aufnahme in eine lokale Audiodatei.
class AudioService {
  // Eine eigene, private Instanz des Recorders.
  final AudioRecorder _fileRecorder = AudioRecorder();

  /// Startet die Aufnahme in eine Datei am angegebenen Pfad.
  Future<void> startRecording(String path) async {
    if (await _fileRecorder.isRecording()) return;

    if (await _fileRecorder.hasPermission()) {
      await _fileRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc), // AAC für .m4a-Dateien
        path: path,
      );
      print("Local file recording STARTED at: $path");
    } else {
      print("AudioService: Microphone permission not granted.");
    }
  }

  /// Stoppt die Aufnahme und gibt den Pfad zur fertigen Datei zurück.
  Future<String?> stopRecording() async {
    if (await _fileRecorder.isRecording()) {
      final path = await _fileRecorder.stop();
      print("Local file recording STOPPED. File is at: $path");
      return path;
    }
    return null;
  }

  /// Gibt die Ressourcen des Recorders frei.
  void dispose() {
    _fileRecorder.dispose();
  }
}
