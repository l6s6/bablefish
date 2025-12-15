// lib/apps/bablefish/services/recording_storage_service.dart

import 'dart:convert';

import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Recording that handles storage of recordings.
class RecordingStorageService {
  static const _recordingsKey = 'recordings_key';

  /// Loads recordings from SharedPreferences.
  Future<List<Recording>> loadRecordings() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? recordingsJson = prefs.getStringList(_recordingsKey);

    if (recordingsJson != null) {
      try {
        return recordingsJson
            .map((json) => Recording.fromJson(jsonDecode(json)))
            .toList();
      } catch (e) {
        print("Fehler beim Deserialisieren der Recordings: $e");
        return [];
      }
    }
    return [];
  }

  /// Saves the list of recordings to SharedPreferences.
  Future<void> saveRecordings(List<Recording> recordings) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> recordingsJson =
        recordings.map((rec) => jsonEncode(rec.toJson())).toList();
    await prefs.setStringList(_recordingsKey, recordingsJson);
  }

  /// Adds a new recording to the list.
  Future<void> addRecording(Recording newRecording) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> recordingsJson =
        prefs.getStringList(_recordingsKey) ?? [];
    recordingsJson.add(jsonEncode(newRecording.toJson()));
    await prefs.setStringList(_recordingsKey, recordingsJson);
  }
}
