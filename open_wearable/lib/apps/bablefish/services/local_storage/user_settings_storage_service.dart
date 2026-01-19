import 'dart:convert';

import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// This class is responsible for saving and loading user settings.
/// It uses SharedPreferences to store the user settings.
class UserSettingsStorageService {
  static const _userSettingsKey = 'user_settings';
  final _uuid = Uuid();

  /// Save user settings to local storage
  Future<void> saveSettings(User user) async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = json.encode(user.toJson());
    await prefs.setString(_userSettingsKey, userJson);
  }

  /// Load user settings from local storage
  Future<User> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString(_userSettingsKey);

    if (userJson == null) {
      // Return default settings if nothing is saved yet
      return User.initial(_uuid.v4());
    }

    return User.fromJson(json.decode(userJson));
  }
}
