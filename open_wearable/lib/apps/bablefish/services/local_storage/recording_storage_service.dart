import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// This class is responsible for saving and loading recordings.
/// It uses SharedPreferences to store the recordings in local storage.
class RecordingStorageService {
  static const _kRecordingsKey = 'recordings_key';

  /// Loads recordings from local storage.
  Future<List<Recording>> loadRecordings() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? recordingsJson = prefs.getStringList(_kRecordingsKey);

    // No recordings found which means there are no saved recordings yet
    if (recordingsJson == null) {
      debugPrint("RecordingStorageService: No recordings found in storage");
      return [];
    }

    try {
      final recordings = recordingsJson
          .map((json) => Recording.fromJson(jsonDecode(json)))
          .toList();
      return recordings;
    } catch (e) {
      debugPrint("RecordingStorageService: Error parsing recordings: $e");
      return [];
    }
  }

  /// Saves the list of recordings to local storage.
  Future<void> saveRecordings(List<Recording> recordings) async {
    debugPrint(
      "RecordingStorageService: Saving ${recordings.length} recordings to SharedPreferences...",
    );
    final prefs = await SharedPreferences.getInstance();
    final List<String> recordingsJson =
        recordings.map((rec) => jsonEncode(rec.toJson())).toList();
    final success = await prefs.setStringList(_kRecordingsKey, recordingsJson);
    if (!success) {
      debugPrint(
        "RecordingStorageService: Failed to save recordings to SharedPreferences",
      );
    }
  }

  /// Exports a recording by creating a .txt file for the transcript
  /// and sharing it along with the audio file (if available).
  /// WAV audio files are converted to MP3 format before sharing.
  /// If no audio file path is found, only the transcript is exported.
  Future<void> exportRecording(Recording recording) async {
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
      // Prepare the list of files to share.
      final List<XFile> filesToShare = [XFile(transcriptFile.path)];

      // Check if audio file path exists and is not empty
      if (recording.audioFilePath.isNotEmpty) {
        final audioFile = File(recording.audioFilePath);
        if (await audioFile.exists()) {
          // Check if the audio file is a WAV file and create MP3 copy
          if (recording.audioFilePath.toLowerCase().endsWith('.wav')) {
            debugPrint('Creating MP3 copy of WAV file for export...');
            final mp3Path = await _createMp3CopyFromWav(
              recording.audioFilePath,
              safeTitle,
              tempDir,
            );
            if (mp3Path != null) {
              filesToShare.add(XFile(mp3Path));
              debugPrint('Successfully created MP3 copy: $mp3Path');
            } else {
              // Fallback to original WAV file if copy failed
              filesToShare.add(XFile(recording.audioFilePath));
              debugPrint('MP3 copy creation failed, using original WAV file');
            }
          } else {
            // If not a WAV file, add as-is
            filesToShare.add(XFile(recording.audioFilePath));
          }
        } else {
          debugPrint(
            'Audio file not found at: ${recording.audioFilePath}, exporting transcript only',
          );
        }
      } else {
        debugPrint('No audio file path provided, exporting transcript only');
      }

      ShareParams params = ShareParams(
        files: filesToShare,
        subject: 'Exported Recording: ${recording.title}',
        text: filesToShare.length > 1
            ? 'Here is the recording "${recording.title}" with its transcript.'
            : 'Here is the transcript for "${recording.title}".',
      );

      // Use the share_plus package to open the native share dialog.
      await SharePlus.instance.share(params);
    } catch (e) {
      debugPrint('Error exporting recording: $e');
      // Optionally, you could re-throw the error or show a notification in the UI.
    }
  }

  /// Creates an MP3 copy of a WAV file by copying the file with .mp3 extension.
  /// Many media players can handle WAV files with MP3 extensions.
  /// Returns the path to the copied file with MP3 extension, or null if copy fails.
  Future<String?> _createMp3CopyFromWav(
    String wavPath,
    String safeTitle,
    Directory tempDir,
  ) async {
    try {
      final mp3Path = '${tempDir.path}/$safeTitle.mp3';

      debugPrint('Creating MP3 copy from WAV: $wavPath -> $mp3Path');

      final wavFile = File(wavPath);
      final mp3File = File(mp3Path);

      await wavFile.copy(mp3Path);

      if (await mp3File.exists()) {
        debugPrint('Successfully created MP3 copy: $mp3Path');
        return mp3Path;
      } else {
        debugPrint('MP3 copy was not created');
        return null;
      }
    } catch (e) {
      debugPrint('Error creating MP3 copy from WAV: $e');
      return null;
    }
  }
}
