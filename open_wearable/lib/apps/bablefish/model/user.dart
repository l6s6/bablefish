import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';

/// Data model representing a user and their application settings.
class User {
  final String _userId;
  final String _username;
  final String? _ltToken;
  final Languages _language;
  final int _ttsVolume;

  String get userId => _userId;
  String get username => _username;
  String? get ltToken => _ltToken;
  Languages get language => _language;
  int get ttsVolume => _ttsVolume;

  const User({
    required String userId,
    required String username,
    required String? ltToken,
    required Languages language,
    required int ttsVolume,
  })  : _userId = userId,
        _username = username,
        _ltToken = ltToken,
        _language = language,
        _ttsVolume = ttsVolume;

  /// Creates a [User] from a JSON map.
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      userId: json['userId'] as String? ?? '',
      username: json['username'] as String? ?? 'User',
      ltToken: json['ltToken'] as String?, // This is nullable, so no cast needed
      ttsVolume: json['ttsVolume'] as int? ?? 80,
      language: Languages.values.byName(json['language'] as String? ?? 'english'),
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
    };
  }

  /// Returns a [User] with default values for initialization.
  static User initial(String newUserId) => User(
        userId: newUserId,
        ltToken: dotenv.env['LT_TOKEN'] ?? '',
        username: 'User',
        language: Languages.english,
        ttsVolume: 80,
      );
}
