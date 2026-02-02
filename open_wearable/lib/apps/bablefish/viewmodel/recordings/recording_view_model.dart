import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/recording_storage_service.dart';

class RecordingViewModel extends ChangeNotifier {
  final RecordingStorageService _storageService;
  final EarableService _earableService;
  final AudioService _audioService;

  final List<Recording> _recordings = [];

  RecordingViewModel({
    required RecordingStorageService storageService,
    required EarableService earableService,
    required AudioService audioService,
  })  : _storageService = storageService,
        _earableService = earableService,
        _audioService = audioService;

  //Getters for View
  List<Recording> get recordings => List.unmodifiable(_recordings);

  /// Saves the changes to the storage service.
  Future<void> _persistChanges() async {
    _recordings.sort((a, b) {
      if (a.isFavourite != b.isFavourite) {
        return a.isFavourite ? -1 : 1;
      }
      return b.startTime.compareTo(a.startTime);
    });
    debugPrint(
        "💾 RecordingViewModel: Saving ${_recordings.length} recordings to storage");
    await _storageService.saveRecordings(_recordings);
    debugPrint("✅ RecordingViewModel: Recordings saved successfully");
    notifyListeners();
  }

  Future<void> fetchRecordings() async {
    debugPrint("📂 RecordingViewModel: Fetching recordings from storage...");
    _recordings
      ..clear()
      ..addAll(await _storageService.loadRecordings());

    // Sort: favorites first, then by date (newest first)
    _recordings.sort((a, b) {
      if (a.isFavourite != b.isFavourite) {
        return a.isFavourite ? -1 : 1;
      }
      return b.startTime.compareTo(a.startTime);
    });
    debugPrint("✅ RecordingViewModel: Loaded ${_recordings.length} recordings");
    notifyListeners();
  }

  Future<void> addRecording(Recording recording) async {
    _recordings.add(recording);
    debugPrint("➕ RecordingViewModel: Added recording: ${recording.title}");
    await _persistChanges();
  }

  Future<void> toggleFavourite(String id) async {
    // find recording by id
    final index = _recordings.indexWhere((r) => r.id == id);
    if (index == -1) return Future.value();
    // toggle isFavorite
    final current = _recordings[index];
    _recordings[index] = current.copyWith(isFavourite: !current.isFavourite);

    debugPrint(
        "⭐ RecordingViewModel: Toggled favourite for: ${_recordings[index].title} (isFavourite: ${_recordings[index].isFavourite})");
    await _persistChanges();
  }

  Future<void> renameRecording(String id, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;

    // Find the recording with matching ID
    final index = _recordings.indexWhere((r) => r.id == id);
    if (index == -1) return;

    // Update the recording title (immutable update using copyWith)
    _recordings[index] = _recordings[index].copyWith(title: trimmed);

    debugPrint("✏️ RecordingViewModel: Renamed recording to: $trimmed");
    await _persistChanges();
  }

  Future<void> deleteRecording(String id) async {
    // Find the recording by ID
    final index = _recordings.indexWhere((r) => r.id == id);
    if (index == -1) return; // Recording not found

    final recording = _recordings[index];

    // Safety check: prevent deletion of favorite recordings
    if (recording.isFavourite) {
      debugPrint(
          "❌ Refusing to delete favourite recording: ${recording.title}");
      return;
    }

    _recordings.removeAt(index);
    debugPrint("🗑️ RecordingViewModel: Deleted recording: ${recording.title}");
    await _persistChanges();
  }

  Future<void> exportRecording(Recording recording) async {
    // TODO: export as .txt (transcript) and/or .mp3 (audio)
    // TODO: OS-share / file picker / save-to-downloads logic (platform-dependent)
  }
}
