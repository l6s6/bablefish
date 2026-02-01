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

  Future<void> fetchRecordings() async {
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
    notifyListeners();
  }

  Future<void> addRecording(Recording recording) async {
    _recordings.add(recording);
    await _storageService.addRecording(recording);
    debugPrint("✅ Recording added and persisted: ${recording.title}");

    // Inline sort: favorites first, newest first
    _recordings.sort((a, b) {
    // 1. Priority: Favorite status
    // If one is favorite and the other isn't, the favorite comes first
      if (a.isFavourite != b.isFavourite) {
      // Return -1 to place 'a' before 'b' if 'a' is favorite
      // Return 1 to place 'b' before 'a' if 'b' is favorite
      return a.isFavourite ? -1 : 1;
      }
  
    // 2. Secondary: Sort by date (most recent first)
    // Compare b to a (reverse order) to get newest recordings first
    // Normally a.compareTo(b) gives ascending order (oldest first)
    // Using b.compareTo(a) gives descending order (newest first) 
      return b.startTime.compareTo(a.startTime);
    });
    notifyListeners();
  }

  void toggleFavourite(String id) {
    // TODO: find recording by id, toggle isFavorite, persistence
    // TODO: await _storageService.saveRecordings(_recordings);
    notifyListeners();
  }

  Future<void> renameRecording(String id, String newTitle) async {
    // TODO: find recording by id, update title (copyWith), persistence
    notifyListeners();
  }

  Future<void> deleteRecording(String id) async {
    // TODO: find recording by id
    // TODO: protect favorites
    // TODO: await _storageService.deleteRecording(recording);
    // TODO: _recordings.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  Future<void> exportRecording(Recording recording) async {
    // TODO: export as .txt (transcript) and/or .mp3 (audio)
    // TODO: OS-share / file picker / save-to-downloads logic (platform-dependent)
  }
}
