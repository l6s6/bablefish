import 'dart:convert';

import 'package:open_wearable/apps/bablefish/model/user_settings_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// This class is responsible for saving and loading user settings.
/// It uses SharedPreferences to store the user settings.
class UserSettingsStorageService {
  static const _userSettingsKey = 'user_settings';
  final _uuid = Uuid();

  /// Save user settings
  Future<void> saveSettings(UserSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    final settingsJson = json.encode(settings.toJson());
    await prefs.setString(_userSettingsKey, settingsJson);
  }

  /// Load user settings
  Future<UserSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final settingsJson = prefs.getString(_userSettingsKey);

    if (settingsJson == null) {
      // Return default settings if nothing is saved yet
      return UserSettings.initial(_uuid.v4());
    }

    return UserSettings.fromJson(json.decode(settingsJson));
  }
}
