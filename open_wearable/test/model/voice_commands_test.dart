import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/voice_commands.dart';

/// Unit tests for the [VoiceCommands] enum.
void main() {
  group('VoiceCommands Enum', () {
    group('Enum Values', () {
      test('should have exactly 2 commands', () {
        expect(VoiceCommands.values.length, 2);
      });

      test('should contain createRoom and joinRoom', () {
        expect(VoiceCommands.values, contains(VoiceCommands.createRoom));
        expect(VoiceCommands.values, contains(VoiceCommands.joinRoom));
      });
    });

    group('allKeywords', () {
      test('createRoom keywords should contain canonical "create room"', () {
        expect(VoiceCommands.createRoom.allKeywords, contains('create room'));
      });

      test('joinRoom keywords should contain canonical "join room"', () {
        expect(VoiceCommands.joinRoom.allKeywords, contains('join room'));
      });

      test(
          'createRoom keywords should not contain joinRoom keywords and vice versa',
          () {
        final createKeywords = VoiceCommands.createRoom.allKeywords.toSet();
        final joinKeywords = VoiceCommands.joinRoom.allKeywords.toSet();
        expect(createKeywords.intersection(joinKeywords), isEmpty);
      });

      test('each command should have multiple keyword aliases', () {
        expect(VoiceCommands.createRoom.allKeywords.length, greaterThan(1));
        expect(VoiceCommands.joinRoom.allKeywords.length, greaterThan(1));
      });

      test('all keywords should be non-empty strings', () {
        for (final command in VoiceCommands.values) {
          for (final keyword in command.allKeywords) {
            expect(
              keyword.isNotEmpty,
              isTrue,
              reason: '$command has empty keyword',
            );
          }
        }
      });

      test('all keywords should follow "prefix suffix" format with a space',
          () {
        for (final command in VoiceCommands.values) {
          for (final keyword in command.allKeywords) {
            expect(
              keyword.contains(' '),
              isTrue,
              reason: 'keyword "$keyword" should contain a space',
            );
          }
        }
      });
    });

    group('getAllKeywords (static)', () {
      test('should return keywords for all commands combined', () {
        final all = VoiceCommands.getAllKeywords();
        final createKeywords = VoiceCommands.createRoom.allKeywords;
        final joinKeywords = VoiceCommands.joinRoom.allKeywords;

        expect(all.length, createKeywords.length + joinKeywords.length);
        for (final kw in createKeywords) {
          expect(all, contains(kw));
        }
        for (final kw in joinKeywords) {
          expect(all, contains(kw));
        }
      });
    });
  });
}
