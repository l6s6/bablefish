import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';

/// Unit tests for the [User] model class.
void main() {
  group('User Model', () {
    late User testUser;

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

    group('Constructor and Getters', () {
      test('should create a User with all required fields', () {
        expect(testUser.userId, 'user-123');
        expect(testUser.username, 'TestUser');
        expect(testUser.ltToken, 'testToken');
        expect(testUser.language, Languages.english);
        expect(testUser.ttsVolume, 80);
        expect(testUser.allowRecording, true);
      });

      test('should accept null ltToken', () {
        const user = User(
          userId: 'no-token',
          username: 'NoToken',
          ltToken: null,
          language: Languages.german,
          allowRecording: false,
          ttsVolume: 50,
        );
        expect(user.ltToken, null);
      });

      test('should accept boundary ttsVolume values', () {
        const quietUser = User(
          userId: 'q',
          username: 'Q',
          ltToken: null,
          language: Languages.english,
          allowRecording: false,
          ttsVolume: 0,
        );
        const loudUser = User(
          userId: 'l',
          username: 'L',
          ltToken: null,
          language: Languages.english,
          allowRecording: false,
          ttsVolume: 100,
        );
        expect(quietUser.ttsVolume, 0);
        expect(loudUser.ttsVolume, 100);
      });
    });

    group('initial Factory', () {
      setUpAll(() async {
        // Load the same .env file used in production so User.initial() can
        // read LT_TOKEN without throwing NotInitializedError.
        await dotenv.load(fileName: 'lib/apps/bablefish/assets/.env');
      });
      test('should create a User with correct default values', () {
        final user = User.initial('new-user-id');

        expect(user.userId, 'new-user-id');
        expect(user.username, 'User');
        expect(user.language, Languages.english);
        expect(user.ttsVolume, 80);
        expect(user.allowRecording, false);
      });

      test('should create unique users with different IDs', () {
        final user1 = User.initial('id-1');
        final user2 = User.initial('id-2');

        expect(user1.userId, 'id-1');
        expect(user2.userId, 'id-2');
        expect(user1.language, user2.language);
        expect(user1.ttsVolume, user2.ttsVolume);
      });
    });

    group('JSON Serialization', () {
      test('toJson should return correct map', () {
        final json = testUser.toJson();

        expect(json['userId'], 'user-123');
        expect(json['username'], 'TestUser');
        expect(json['ltToken'], 'testToken');
        expect(json['language'], 'english');
        expect(json['ttsVolume'], 80);
        expect(json['allowRecording'], true);
      });

      test('fromJson should create correct User object', () {
        final json = {
          'userId': 'json-user-id',
          'username': 'JSONUser',
          'ltToken': 'json-token',
          'language': 'french',
          'ttsVolume': 65,
          'allowRecording': false,
        };

        final user = User.fromJson(json);

        expect(user.userId, 'json-user-id');
        expect(user.username, 'JSONUser');
        expect(user.ltToken, 'json-token');
        expect(user.language, Languages.french);
        expect(user.ttsVolume, 65);
        expect(user.allowRecording, false);
      });

      test('fromJson should apply default values for missing optional fields',
          () {
        final json = <String, dynamic>{'userId': 'min-id'};
        final user = User.fromJson(json);

        expect(user.username, 'User');
        expect(user.language, Languages.english);
        expect(user.ttsVolume, 80);
        expect(user.allowRecording, false);
      });

      test('toJson and fromJson should be reversible', () {
        final json = testUser.toJson();
        final reconstructed = User.fromJson(json);

        expect(reconstructed.userId, testUser.userId);
        expect(reconstructed.username, testUser.username);
        expect(reconstructed.ltToken, testUser.ltToken);
        expect(reconstructed.language, testUser.language);
        expect(reconstructed.ttsVolume, testUser.ttsVolume);
        expect(reconstructed.allowRecording, testUser.allowRecording);
      });

      test('fromJson should work with all language enum values', () {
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

      test('fromJson should throw for invalid language string', () {
        final json = {
          'userId': 'test-id',
          'username': 'TestUser',
          'language': 'klingon',
          'ttsVolume': 50,
        };
        expect(() => User.fromJson(json), throwsArgumentError);
      });
    });

    group('Edge Cases', () {
      test('should handle empty and unicode usernames', () {
        const emptyName = User(
          userId: 'e',
          username: '',
          ltToken: null,
          language: Languages.english,
          allowRecording: false,
          ttsVolume: 80,
        );
        const unicodeName = User(
          userId: 'u',
          username: '日本語ユーザー',
          ltToken: null,
          language: Languages.japanese,
          allowRecording: false,
          ttsVolume: 80,
        );

        expect(emptyName.username, '');
        expect(unicodeName.username, '日本語ユーザー');
      });
    });
  });
}
