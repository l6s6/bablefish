import 'dart:convert';

import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// This class is responsible for saving and loading user settings.
/// It uses SharedPreferences to store the user settings in local storage.
class UserSettingsStorageService {
  static const _userSettingsKey = 'user_settings';
  final _uuid = Uuid();
  final Future<SharedPreferences> Function() _prefsFactory;

  UserSettingsStorageService({
    Future<SharedPreferences> Function()? prefsFactory,
  }) : _prefsFactory = prefsFactory ?? SharedPreferences.getInstance;

  /// Save user settings to local storage in JSON format.
  Future<void> saveSettings(User user) async {
    final prefs = await _prefsFactory();
    final userJson = json.encode(user.toJson());
    await prefs.setString(_userSettingsKey, userJson);
  }

  /// Load user settings from local storage or create a new one if no settings are found.
  Future<User> loadSettings() async {
    final prefs = await _prefsFactory();
    final userJson = prefs.getString(_userSettingsKey);

    if (userJson == null) {
      // No user settings found => create a new one since this is the first time the app is opened
      return User.initial(_uuid.v4());
    }

    return User.fromJson(json.decode(userJson));
  }
}
