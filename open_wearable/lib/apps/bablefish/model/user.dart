import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';

/// Data model representing a user and their application settings.
class User {
  static const String _kDefaultUsername = 'User';
  static const Languages _kDefaultLanguage = Languages.english;
  static const int _kDefaultTTSVolume = 80;

  final String _userId;
  final String _username;
  final String? _ltToken;
  final Languages _language;
  final int _ttsVolume;
  final bool _allowRecording;

  String get userId => _userId;
  String get username => _username;
  String? get ltToken => _ltToken;
  Languages get language => _language;
  bool get allowRecording => _allowRecording;
  int get ttsVolume => _ttsVolume;

  const User({
    required String userId,
    required String username,
    required String? ltToken,
    required Languages language,
    required int ttsVolume,
    required bool allowRecording,
  })  : _userId = userId,
        _username = username,
        _ltToken = ltToken,
        _language = language,
        _ttsVolume = ttsVolume,
        _allowRecording = allowRecording;

  /// Creates a [User] from a JSON map.
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      userId: json['userId'] as String? ?? dotenv.env['LT_TOKEN'] ?? '',
      username: json['username'] as String? ?? _kDefaultUsername,
      ltToken:
          json['ltToken'] as String?, // This is nullable, so no cast needed
      ttsVolume: json['ttsVolume'] as int? ?? _kDefaultTTSVolume,
      language: Languages.values
          .byName(json['language'] as String? ?? _kDefaultLanguage.name),
      // Dont allow recording by default
      allowRecording: json['allowRecording'] as bool? ?? false,
    );
  }

  /// Converts the [User] to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'userId': _userId,
      'username': _username,
      'ltToken': _ltToken,
      'language': _language.name,
      'ttsVolume': _ttsVolume,
      'allowRecording': _allowRecording,
    };
  }

  /// Returns a [User] with default values for initialization.
  static User initial(String newUserId) => User(
        userId: newUserId,
        ltToken: dotenv.env['LT_TOKEN'] ?? '',
        username: _kDefaultUsername,
        language: _kDefaultLanguage,
        allowRecording: false,
        ttsVolume: _kDefaultTTSVolume,
      );
}
