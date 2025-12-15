// lib/apps/bablefish/view_model/recording_view_model.dart

import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/model/services/recording_storage_service.dart';

/// Recording that handles storage of recordings.
class RecordingViewModel extends ChangeNotifier {
  final RecordingStorageService _storageService;
  List<Recording> _recordings = [];
  List<Recording> get recordings => _recordings;

  RecordingViewModel(this._recordings)
      : _storageService = RecordingStorageService();

  /// Loads recordings from the storage service.
  Future<void> fetchRecordings() async {
    _recordings = await _storageService.loadRecordings();
    notifyListeners();
  }

  /// Saves the changes to the storage service. This method is called when
  /// changes are made.
  Future<void> _persistChanges() async {
    await _storageService.saveRecordings(_recordings);
    notifyListeners();
  }

  /// Add a new recording to the list.
  Future<void> addRecording(Recording recording) async {
    _recordings.add(recording);
    await _persistChanges();
  }

  /// Renames a recording.
  Future<void> renameRecording(String recordingId, String newTitle) async {
    final index = _recordings.indexWhere((rec) => rec.id == recordingId);
    if (index != -1) {
      _recordings[index] = _recordings[index].copyWith(title: newTitle);
      await _persistChanges();
    }
  }

  /// Toggles the favourite status of a recording.
  Future<void> toggleFavourite(String recordingId) async {
    final index = _recordings.indexWhere((rec) => rec.id == recordingId);
    if (index != -1) {
      final currentRecording = _recordings[index];
      _recordings[index] =
          currentRecording.copyWith(isFavourite: !currentRecording.isFavourite);
      await _persistChanges();
    }
  }

  /// Deletes a recording from the list.
  Future<void> deleteRecording(String recordingId) async {
    _recordings.removeWhere((rec) => rec.id == recordingId);
    await _persistChanges();
  }

  /// Exports a recording to a file.
  Future<void> exportRecording(String recordingId) async {
    final recording = _recordings.firstWhere((rec) => rec.id == recordingId,
        orElse: () => throw Exception("Recording not found"));

    print('--- EXPORTING RECORDING ---');
    print('Title: ${recording.title}');
    print('Audio Path: ${recording.audioFilePath}');
    print('Transcript: ${recording.transcript}');
    // TODO:
  }
}
