import 'dart:convert';

import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// This class is responsible for saving and loading recordings.
/// It uses SharedPreferences to store the recordings in a list of JSON strings.
class RecordingStorageService {
  static const _recordingsListKey = 'recordings_list';

  /// Save all recordings to SharedPreferences
  Future<void> saveRecordings(List<Recording> recordings) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> recordingsJson =
        recordings.map((rec) => json.encode(rec.toJson())).toList();
    await prefs.setStringList(_recordingsListKey, recordingsJson);
  }

  /// Load all recordings from SharedPreferences
  Future<List<Recording>> loadRecordings() async {
    final prefs = await SharedPreferences.getInstance();
    final recordingsJson = prefs.getStringList(_recordingsListKey);
    if (recordingsJson == null) {
      return [];
    }
    return recordingsJson
        .map((recJson) => Recording.fromJson(json.decode(recJson)))
        .toList();
  }

  /// Add a new recording to the list
  Future<void> addRecording(Recording newRecording) async {
    List<Recording> recordings = await loadRecordings();
    // Remove old recording with same path if it exists, to avoid duplicates on update
    recordings
        .removeWhere((rec) => rec.audioFilePath == newRecording.audioFilePath);
    recordings.add(newRecording);
    await saveRecordings(recordings);
  }

  /// Delete a recording from the list
  Future<void> deleteRecording(String audioFilePath) async {
    List<Recording> recordings = await loadRecordings();
    recordings.removeWhere((rec) => rec.audioFilePath == audioFilePath);
    await saveRecordings(recordings);
  }
}
