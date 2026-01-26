import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/user_settings_storage_service.dart';

/// Manages loading and saving user settings.
class SettingsViewModel extends ChangeNotifier {
  User _user;
  final UserSettingsStorageService _storageService;

  // Constructor
  // CHANGED FROM ENTWURD
  SettingsViewModel(
      {required UserSettingsStorageService storageService, required User user})
      : _storageService = storageService,
        _user = user;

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
