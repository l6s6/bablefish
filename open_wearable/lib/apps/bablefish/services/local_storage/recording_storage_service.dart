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
    final prefs = await SharedPreferences.getInstance();
    final List<String>? recordingsJson = prefs.getStringList(_recordingsKey);

    // No recordings found which means there are no saved recordings yet
    if (recordingsJson == null) return [];

    try {
      return recordingsJson
          .map((json) => Recording.fromJson(jsonDecode(json)))
          .toList();
    } catch (e) {
      debugPrint("❌ RecordingStorageService: Error parsing recordings: $e");
      return [];
    }
  }

  /// Saves the list of recordings to local storage.
  Future<void> saveRecordings(List<Recording> recordings) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> recordingsJson =
        recordings.map((rec) => jsonEncode(rec.toJson())).toList();
    await prefs.setStringList(_recordingsKey, recordingsJson);
  }

  /// Adds a new recording to the list of recordings and saves it to local storage.
  Future<void> addRecording(Recording newRecording) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> recordingsJson =
        prefs.getStringList(_recordingsKey) ?? [];
    recordingsJson.add(jsonEncode(newRecording.toJson()));
    await prefs.setStringList(_recordingsKey, recordingsJson);
  }
}
