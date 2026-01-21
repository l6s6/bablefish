import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/user_settings_storage_service.dart';

class SettingsViewModel extends ChangeNotifier {
  User _user;
  final UserSettingsStorageService _storageService;

  // Constructor
  SettingsViewModel(
      {required User user, required UserSettingsStorageService storageService})
      : _user = user,
        _storageService = storageService;

  User get user => _user;

  /// Loads saved settings and sets initial ViewModel state.
  Future<void> loadSettings() async {
    _user = await _storageService.loadSettings();
    notifyListeners();
  }

  /// Updates the current settings and saves them to local storage.
  Future<void> updateSettings(User newUser) async {
    _user = newUser;
    await _storageService.saveSettings(newUser);
    notifyListeners();
  }
}
