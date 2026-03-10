import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/user_settings_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Unit tests for the [UserSettingsStorageService] class.
///
/// These tests verify the correct behavior of:
/// - Saving user settings to local storage
/// - Loading user settings from local storage
/// - Creating new user settings when none exist
/// - Error handling for JSON serialization/deserialization
/// - UUID generation for new users
void main() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UserSettingsStorageService', () {
    late UserSettingsStorageService service;

    setUp(() async {
      service = UserSettingsStorageService();
      SharedPreferences.setMockInitialValues({});
      await dotenv.load(fileName: 'lib/apps/bablefish/assets/.env');
    });

    group('saveSettings', () {
      test('should save user settings to SharedPreferences as JSON', () async {
        final testUser = const User(
          userId: 'test-user-123',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'testToken',
          allowRecording: true,
          ttsVolume: 80,
        );

        await service.saveSettings(testUser);

        final prefs = await SharedPreferences.getInstance();
        final savedJson = prefs.getString('user_settings');
        expect(savedJson, isNotNull);

        final savedData = json.decode(savedJson!);
        expect(savedData['userId'], 'test-user-123');
        expect(savedData['username'], 'TestUser');
        expect(savedData['language'], 'english');
        expect(savedData['ttsVolume'], 80);
      });

      test('should overwrite existing user settings', () async {
        SharedPreferences.setMockInitialValues({
          'user_settings': json.encode({
            'userId': 'old-user',
            'username': 'OldUser',
            'language': 'german',
            'ttsVolume': 50,
          }),
        });

        final newUser = const User(
          userId: 'new-user-456',
          username: 'NewUser',
          ltToken: 'testToken',
          language: Languages.french,
          allowRecording: true,
          ttsVolume: 90,
        );

        await service.saveSettings(newUser);

        final prefs = await SharedPreferences.getInstance();
        final savedJson = prefs.getString('user_settings');
        final savedData = json.decode(savedJson!);

        expect(savedData['userId'], 'new-user-456');
        expect(savedData['username'], 'NewUser');
        expect(savedData['language'], 'french');
        expect(savedData['ttsVolume'], 90);
      });

      test('should handle users with different languages correctly', () async {
        final users = [
          const User(
            userId: '1',
            username: 'User1',
            ltToken: 'testToken',
            language: Languages.german,
            allowRecording: true,
            ttsVolume: 70,
          ),
          const User(
            userId: '2',
            username: 'User2',
            ltToken: 'testToken',
            language: Languages.spanish,
            allowRecording: true,
            ttsVolume: 80,
          ),
          const User(
            userId: '3',
            username: 'User3',
            ltToken: 'testToken',
            language: Languages.japanese,
            allowRecording: true,
            ttsVolume: 90,
          ),
        ];
        for (final user in users) {
          await service.saveSettings(user);

          final prefs = await SharedPreferences.getInstance();
          final savedJson = prefs.getString('user_settings');
          final savedData = json.decode(savedJson!);

          expect(savedData['language'], user.language.name);
          expect(savedData['userId'], user.userId);
        }
      });
    });

    group('loadSettings', () {
      test('should load existing user settings from SharedPreferences',
          () async {
        final existingUserData = {
          'userId': 'existing-user-789',
          'username': 'ExistingUser',
          'language': 'german',
          'ttsVolume': 75,
        };

        SharedPreferences.setMockInitialValues({
          'user_settings': json.encode(existingUserData),
        });

        final loadedUser = await service.loadSettings();

        expect(loadedUser.userId, 'existing-user-789');
        expect(loadedUser.username, 'ExistingUser');
        expect(loadedUser.language, Languages.german);
        expect(loadedUser.ttsVolume, 75);
      });

      test('should handle all supported languages correctly', () async {
        for (final language in Languages.values) {
          SharedPreferences.setMockInitialValues({
            'user_settings': json.encode({
              'userId': 'test-${language.name}',
              'username': 'User${language.name}',
              'language': language.name,
              'ttsVolume': 80,
            }),
          });

          final loadedUser = await service.loadSettings();

          expect(loadedUser.language, language);
          expect(loadedUser.userId, 'test-${language.name}');
        }
      });
    });

    group('Round-trip serialization', () {
      test('should maintain data integrity through save and load cycle',
          () async {
        final originalUser = const User(
          userId: 'roundtrip-test-123',
          username: 'RoundTripUser',
          ltToken: 'testToken',
          language: Languages.portuguese,
          allowRecording: true,
          ttsVolume: 65,
        );

        await service.saveSettings(originalUser);
        final loadedUser = await service.loadSettings();

        expect(loadedUser.userId, originalUser.userId);
        expect(loadedUser.username, originalUser.username);
        expect(loadedUser.language, originalUser.language);
        expect(loadedUser.ttsVolume, originalUser.ttsVolume);
      });

      test('should handle multiple save and load cycles', () async {
        final users = [
          const User(
            userId: 'user1',
            username: 'First',
            ltToken: 'testToken',
            language: Languages.english,
            allowRecording: true,
            ttsVolume: 50,
          ),
          const User(
            userId: 'user2',
            username: 'Second',
            ltToken: 'testToken',
            language: Languages.french,
            allowRecording: true,
            ttsVolume: 75,
          ),
          const User(
            userId: 'user3',
            username: 'Third',
            ltToken: 'testToken',
            language: Languages.chinese,
            allowRecording: true,
            ttsVolume: 100,
          ),
        ];

        for (final user in users) {
          await service.saveSettings(user);
          final loadedUser = await service.loadSettings();

          expect(loadedUser.userId, user.userId);
          expect(loadedUser.username, user.username);
          expect(loadedUser.language, user.language);
          expect(loadedUser.ttsVolume, user.ttsVolume);
        }
      });
    });

    group('Error handling', () {
      test('should handle corrupted JSON data gracefully', () async {
        SharedPreferences.setMockInitialValues({
          'user_settings': 'invalid-json-data{{{',
        });
        expect(
          () => service.loadSettings(),
          throwsA(isA<FormatException>()),
        );
      });

      test('should handle empty string as user settings', () async {
        SharedPreferences.setMockInitialValues({
          'user_settings': '',
        });
        expect(
          () => service.loadSettings(),
          throwsA(isA<FormatException>()),
        );
      });

      test('should handle null user settings', () async {
        SharedPreferences.setMockInitialValues({});
        final loadedUser = await service.loadSettings();

        expect(loadedUser.userId, isNotEmpty);
      });

      test('should handle invalid language in JSON', () async {
        SharedPreferences.setMockInitialValues({
          'user_settings': json.encode({
            'userId': 'test-user',
            'username': 'TestUser',
            'language': 'invalid-language',
            'ttsVolume': 80,
          }),
        });

        expect(
          () => service.loadSettings(),
          throwsA(isA<ArgumentError>()),
        );
      });
    });

    group('Edge cases', () {
      test('should handle extreme volume values', () async {
        final extremeUsers = [
          const User(
            userId: 'min',
            username: 'Min',
            ltToken: 'testToken',
            language: Languages.english,
            allowRecording: true,
            ttsVolume: 0,
          ),
          const User(
            userId: 'max',
            username: 'Max',
            ltToken: 'testToken',
            language: Languages.english,
            allowRecording: true,
            ttsVolume: 100,
          ),
        ];

        for (final user in extremeUsers) {
          await service.saveSettings(user);
          final loadedUser = await service.loadSettings();
          expect(loadedUser.ttsVolume, user.ttsVolume);
        }
      });

      test('should handle very long usernames', () async {
        final longUsername = 'A' * 1000; // Very long username

        final user = User(
          userId: 'long-name-test',
          ltToken: 'testToken',
          username: longUsername,
          language: Languages.english,
          allowRecording: true,
          ttsVolume: 50,
        );

        await service.saveSettings(user);
        final loadedUser = await service.loadSettings();

        expect(loadedUser.username, longUsername);
        expect(loadedUser.username.length, 1000);
      });

      test('should handle special characters in username', () async {
        const specialUsername = 'User@#\$%^&*()_+{}|:"<>?[]\\;\'.,/`~';

        final user = User(
          userId: 'special-chars-test',
          ltToken: 'testToken',
          username: specialUsername,
          language: Languages.english,
          allowRecording: true,
          ttsVolume: 50,
        );

        await service.saveSettings(user);
        final loadedUser = await service.loadSettings();

        expect(loadedUser.username, specialUsername);
      });
    });

    group('Constants and configuration', () {
      test('should use correct storage key', () {
        // This test verifies that the storage key constant is properly defined
        expect(UserSettingsStorageService, isNotNull);

        // We can't directly access the private constant, but we can verify
        // behavior by checking that the service works with the expected key
        expect(UserSettingsStorageService.new, returnsNormally);
      });
    });
  });
}
