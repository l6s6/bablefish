import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/model/services/recording_storage_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// ViewModel that handles storage and business logic for recordings.
class RecordingViewModel extends ChangeNotifier {
  final RecordingStorageService _storageService;
  List<Recording> _recordings = [];
  List<Recording> get recordings => _recordings;

  RecordingViewModel() : _storageService = RecordingStorageService() {
    fetchRecordings();
  }

  /// Loads recordings from the storage service.
  Future<void> fetchRecordings() async {
    _recordings = await _storageService.loadRecordings();
    notifyListeners();
  }

  /// Saves the changes to the storage service.
  Future<void> _persistChanges() async {
    await _storageService.saveRecordings(_recordings);
    notifyListeners();
  }

  /// Adds a new recording to the list.
  Future<void> addRecording(Recording recording) async {
    _recordings.add(recording);
    await _persistChanges();
  }

  /// Renames a recording, identified by its unique audio file path.
  Future<void> renameRecording(String id, String newTitle) async {
    final index = _recordings.indexWhere((rec) => rec.id == id);
    if (index != -1) {
      _recordings[index] = _recordings[index].copyWith(title: newTitle);
      await _persistChanges();
    }
  }

  /// Toggles the favourite status of a recording.
  Future<void> toggleFavourite(String id) async {
    final index = _recordings.indexWhere((rec) => rec.id == id);
    if (index != -1) {
      final currentRecording = _recordings[index];
      _recordings[index] =
          currentRecording.copyWith(isFavourite: !currentRecording.isFavourite);
      await _persistChanges();
    }
  }

  /// Deletes the recording from the list and the storage.
  Future<void> deleteRecording(String id) async {
    final recordingToDelete = _recordings.firstWhere(
      (rec) => rec.id == id,
      orElse: () => throw Exception("Recording not found"),
    );
    final filePath = recordingToDelete.audioFilePath;

    _recordings.removeWhere((rec) => rec.id == id);
    await _persistChanges();

    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        print("Associated audio file deleted: $filePath");
      }
    } catch (e) {
      print("Error deleting audio file: $e");
    }
  }

  /// Exports a recording by creating a .txt file for the transcript
  /// and sharing it along with the audio file.
  Future<void> exportRecording(Recording recording) async {
    print('--- EXPORTING RECORDING ---');

    try {
      // Get a temporary directory to store the transcript file.
      final tempDir = await getTemporaryDirectory();

      // Create a valid file name from the title.
      final safeTitle =
          recording.title.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      final transcriptFilePath = '${tempDir.path}/$safeTitle.txt';
      final transcriptFile = File(transcriptFilePath);

      // Write the transcript to the .txt file.
      await transcriptFile.writeAsString(recording.transcript);
      print('Transcript saved to: ${transcriptFile.path}');

      // Prepare the list of files to share.
      final List<XFile> filesToShare = [
        XFile(recording.audioFilePath), // The original audio file
        XFile(transcriptFile.path), // The new transcript file
      ];

      ShareParams params = ShareParams(
        files: filesToShare,
        subject: 'Exported Recording: ${recording.title}',
        text: 'Here is the recording "${recording.title}" with its transcript.',
      );

      // Use the share_plus package to open the native share dialog.
      await SharePlus.instance.share(params);

      print('Successfully initiated sharing for recording: ${recording.title}');
    } catch (e) {
      print('Error exporting recording: $e');
      // Optionally, you could re-throw the error or show a notification in the UI.
    }
  }
}
