import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';

/// Unit tests for the [User] model class.
///
/// These tests verify the correct behavior of:
/// - Object construction with required fields
/// - Getter methods for all properties
/// - The [initial] factory method for creating default users
/// - JSON serialization and deserialization (toJson/fromJson)
/// - Edge cases like empty strings and special characters
void main() {
  /// Test group for the User model class.
  group('User Model', () {
    late User testUser;

    /// Sets up the test fixtures before each test.
    /// Creates a sample User object with predefined values.
    setUp(() {
      testUser = const User(
        userId: 'user-123',
        username: 'TestUser',
        ltToken: 'testToken',
        language: Languages.english,
        allowRecording: true,
        ttsVolume: 80,
      );
    });

    /// Tests for the constructor and getter methods.
    group('Constructor and Getters', () {
      /// Verifies that a User is created with all required fields
      /// and that all getters return the expected values.
      test('should create a User with all required fields', () {
        expect(testUser.userId, 'user-123');
        expect(testUser.username, 'TestUser');
        expect(testUser.language, Languages.english);
        expect(testUser.ttsVolume, 80);
      });

      /// Verifies that a User can be created with a different language setting.
      test('should create a User with different language', () {
        const germanUser = User(
          userId: 'user-456',
          username: 'GermanUser',
          ltToken: 'testToken',
          language: Languages.german,
          allowRecording: true,
          ttsVolume: 70,
        );

        expect(germanUser.language, Languages.german);
      });

      /// Verifies that a User can be created with volume set to 0 (minimum).
      test('should create a User with minimum volume', () {
        const quietUser = User(
          userId: 'user-quiet',
          username: 'QuietUser',
          ltToken: 'testToken',
          language: Languages.french,
          allowRecording: true,
          ttsVolume: 0,
        );

        expect(quietUser.ttsVolume, 0);
      });

      /// Verifies that a User can be created with volume set to 100 (maximum).
      test('should create a User with maximum volume', () {
        const loudUser = User(
          userId: 'user-loud',
          username: 'LoudUser',
          language: Languages.spanish,
          allowRecording: true,
          ltToken: 'testToken',
          ttsVolume: 100,
        );

        expect(loudUser.ttsVolume, 100);
      });
    });

    /// Tests for the initial factory method which creates users with default values.
    group('initial Factory', () {
      /// Verifies that the initial factory creates a User with default values
      /// (username: 'User', language: English, ttsVolume: 80).
      test('should create a User with default values', () {
        final initialUser = User.initial('new-user-id');

        expect(initialUser.userId, 'new-user-id');
        expect(initialUser.username, 'User');
        expect(initialUser.language, Languages.english);
        expect(initialUser.ttsVolume, 80);
      });

      /// Verifies that the initial factory creates distinct users
      /// with different IDs but identical default settings.
      test('should create different users with different ids', () {
        final user1 = User.initial('id-1');
        final user2 = User.initial('id-2');

        expect(user1.userId, 'id-1');
        expect(user2.userId, 'id-2');
        expect(user1.username, user2.username);
        expect(user1.language, user2.language);
        expect(user1.ttsVolume, user2.ttsVolume);
      });
    });

    /// Tests for JSON serialization (toJson) and deserialization (fromJson).
    group('JSON Serialization', () {
      /// Verifies that toJson returns a map with all properties correctly serialized,
      /// including the language enum converted to its name string.
      test('toJson should return correct map', () {
        final json = testUser.toJson();

        expect(json['userId'], 'user-123');
        expect(json['username'], 'TestUser');
        expect(json['language'], 'english');
        expect(json['ttsVolume'], 80);
      });

      /// Verifies that toJson correctly serializes different language values.
      test('toJson should correctly serialize different languages', () {
        const germanUser = User(
          userId: 'german-user',
          username: 'Hans',
          ltToken: 'testToken',
          language: Languages.german,
          allowRecording: true,
          ttsVolume: 75,
        );

        final json = germanUser.toJson();

        expect(json['language'], 'german');
      });

      /// Verifies that fromJson correctly parses a JSON map and creates
      /// a User object with all properties set correctly.
      test('fromJson should create correct User object', () {
        final json = {
          'userId': 'json-user-id',
          'username': 'JSONUser',
          'language': 'french',
          'ttsVolume': 65,
        };

        final user = User.fromJson(json);

        expect(user.userId, 'json-user-id');
        expect(user.username, 'JSONUser');
        expect(user.language, Languages.french);
        expect(user.ttsVolume, 65);
      });

      /// Verifies that serialization is reversible: toJson followed by fromJson
      /// should produce a User with identical values.
      test('toJson and fromJson should be reversible', () {
        final json = testUser.toJson();
        final reconstructedUser = User.fromJson(json);

        expect(reconstructedUser.userId, testUser.userId);
        expect(reconstructedUser.username, testUser.username);
        expect(reconstructedUser.language, testUser.language);
        expect(reconstructedUser.ttsVolume, testUser.ttsVolume);
      });

      /// Verifies that fromJson correctly handles all language enum values.
      test('fromJson should work with all languages', () {
        for (final language in Languages.values) {
          final json = {
            'userId': 'test-id',
            'username': 'TestUser',
            'language': language.name,
            'ttsVolume': 50,
          };

          final user = User.fromJson(json);
          expect(user.language, language);
        }
      });

      /// Verifies that fromJson throws an ArgumentError when provided
      /// with an invalid language string.
      test('fromJson should throw for invalid language', () {
        final json = {
          'userId': 'test-id',
          'username': 'TestUser',
          'language': 'invalidLanguage',
          'ttsVolume': 50,
        };

        expect(() => User.fromJson(json), throwsArgumentError);
      });
    });

    /// Tests for edge cases and boundary conditions.
    group('Edge Cases', () {
      /// Verifies that a User can be created with an empty username.
      test('should handle empty username', () {
        const emptyNameUser = User(
          userId: 'empty-name',
          username: '',
          ltToken: 'testToken',
          language: Languages.english,
          allowRecording: true,
          ttsVolume: 80,
        );

        expect(emptyNameUser.username, '');
      });

      /// Verifies that a User can be created with special characters in the username.
      test('should handle special characters in username', () {
        const specialUser = User(
          userId: 'special-id',
          username: 'User@123!#\$%',
          ltToken: 'testToken',
          language: Languages.english,
          allowRecording: true,
          ttsVolume: 80,
        );

        expect(specialUser.username, 'User@123!#\$%');
      });

      /// Verifies that a User can be created with unicode characters (e.g., Japanese) in the username.
      test('should handle unicode characters in username', () {
        const unicodeUser = User(
          userId: 'unicode-id',
          username: '日本語ユーザー',
          ltToken: 'testToken',
          language: Languages.japanese,
          allowRecording: true,
          ttsVolume: 80,
        );

        expect(unicodeUser.username, '日本語ユーザー');
      });
    });
  });
}
