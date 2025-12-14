import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/services/user_settings_storage_service.dart';
import 'package:open_wearable/apps/bablefish/model/user_settings_model.dart';

/// Manages loading and saving user settings.
class SettingsViewModel extends ChangeNotifier {
  final UserSettingsStorageService _storageService;
  late UserSettings _userSettings;

  SettingsViewModel(this._userSettings)
      : _storageService = UserSettingsStorageService();

  UserSettings get userSettings => _userSettings;

  /// Loads settings from local storage.
  Future<void> loadSettings() async {
    _userSettings = await _storageService.loadSettings();
    notifyListeners();
  }

  /// Updates the current settings and saves them to local storage.
  Future<void> updateSettings(UserSettings newSettings) async {
    _userSettings = newSettings;
    await _storageService.saveSettings(newSettings);
    notifyListeners();
  }
}
