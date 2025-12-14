import 'package:open_wearable/apps/bablefish/model/languages.dart';

/// This class represents the user settings.
class UserSettings {
  final String _userId;
  final String _username;
  final Languages _language;
  final int _ttsVolume;

  String get userId => _userId;
  String get username => _username;
  Languages get language => _language;
  int get ttsVolume => _ttsVolume;

  const UserSettings({
    required String userId,
    required String username,
    required Languages language,
    required int ttsVolume,
  })  : _userId = userId,
        _username = username,
        _language = language,
        _ttsVolume = ttsVolume;

  /// Creates a UserSettings object from a JSON map.
  /// Throws a FormatException if the JSON map is invalid.
  factory UserSettings.fromJson(Map<String, dynamic> json) {
    return UserSettings(
      userId: json['userId'] as String,
      username: json['username'] as String,
      ttsVolume: json['ttsVolume'] as int,
      language: Languages.values.byName(json['language'] as String),
    );
  }

  /// Converts the object to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'userId': _userId,
      'username': _username,
      'language': _language.name,
      'ttsVolume': _ttsVolume,
    };
  }

  /// Creates new user settings with default values.
  static UserSettings initial(String newUserId) => UserSettings(
        userId: newUserId,
        username: 'Anonymous',
        language: Languages.english,
        ttsVolume: 80,
      );
}
