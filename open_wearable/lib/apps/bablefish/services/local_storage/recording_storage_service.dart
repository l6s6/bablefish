import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// This class is responsible for saving and loading recordings.
/// It uses SharedPreferences to store the recordings in local storage.
class RecordingStorageService {
  static const _recordingsKey = 'recordings_key';

  /// Loads recordings from local storage.
  Future<List<Recording>> loadRecordings() async {
    debugPrint(
        "📖 RecordingStorageService: Loading recordings from SharedPreferences...");
    final prefs = await SharedPreferences.getInstance();
    final List<String>? recordingsJson = prefs.getStringList(_recordingsKey);

    // No recordings found which means there are no saved recordings yet
    if (recordingsJson == null) {
      debugPrint("📖 RecordingStorageService: No recordings found in storage");
      return [];
    }

    try {
      final recordings = recordingsJson
          .map((json) => Recording.fromJson(jsonDecode(json)))
          .toList();
      debugPrint(
          "✅ RecordingStorageService: Loaded ${recordings.length} recordings from storage");
      return recordings;
    } catch (e) {
      debugPrint("❌ RecordingStorageService: Error parsing recordings: $e");
      return [];
    }
  }

  /// Saves the list of recordings to local storage.
  Future<void> saveRecordings(List<Recording> recordings) async {
    debugPrint(
        "💾 RecordingStorageService: Saving ${recordings.length} recordings to SharedPreferences...");
    final prefs = await SharedPreferences.getInstance();
    final List<String> recordingsJson =
        recordings.map((rec) => jsonEncode(rec.toJson())).toList();
    final success = await prefs.setStringList(_recordingsKey, recordingsJson);
    if (success) {
      debugPrint(
          "✅ RecordingStorageService: Successfully saved recordings to SharedPreferences");
    } else {
      debugPrint(
          "❌ RecordingStorageService: Failed to save recordings to SharedPreferences");
    }
  }
}
