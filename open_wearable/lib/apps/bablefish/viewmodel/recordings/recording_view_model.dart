import 'package:flutter/foundation.dart';

import 'package:open_wearable/apps/bablefish/model/recording.dart';

import 'package:open_wearable/apps/bablefish/services/local_storage/recording_storage_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';

class RecordingViewModel extends ChangeNotifier{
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
    // TODO: _recordings
    //   ..clear()
    //   ..addAll(await _storageService.loadRecordings());
    // TODO: sort (z.B. favorites at the top, then and inside favorites by date)
    notifyListeners();
  }

  Future<void> addRecording(Recording recording) async {
    // TODO: _recordings.add(recording);
    // TODO: await _storageService.addRecording(recording);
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
