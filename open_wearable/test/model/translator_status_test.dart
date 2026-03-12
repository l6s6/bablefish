import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';

/// Unit tests for the [TranslatorStatus] enum.
void main() {
  group('TranslatorStatus Enum', () {
    group('Enum Values', () {
      test('should have exactly 7 status values', () {
        expect(TranslatorStatus.values.length, 7);
      });

      test('should contain all expected status values', () {
        expect(TranslatorStatus.values, contains(TranslatorStatus.ready));
        expect(
          TranslatorStatus.values,
          contains(TranslatorStatus.initializing),
        );
        expect(
          TranslatorStatus.values,
          contains(TranslatorStatus.sessionCreated),
        );
        expect(TranslatorStatus.values, contains(TranslatorStatus.translating));
        expect(TranslatorStatus.values, contains(TranslatorStatus.muted));
        expect(TranslatorStatus.values, contains(TranslatorStatus.ended));
        expect(TranslatorStatus.values, contains(TranslatorStatus.error));
      });
    });

    group('Display Names', () {
      test('should have correct display names', () {
        expect(TranslatorStatus.ready.displayName, 'Ready');
        expect(TranslatorStatus.initializing.displayName, 'Initializing...');
        expect(TranslatorStatus.sessionCreated.displayName, 'Session created');
        expect(
          TranslatorStatus.translating.displayName,
          'Live translation active',
        );
        expect(TranslatorStatus.muted.displayName, 'Muted');
        expect(TranslatorStatus.ended.displayName, 'Ended');
        expect(TranslatorStatus.error.displayName, 'Error');
      });

      test('toString should return the display name', () {
        expect(TranslatorStatus.ready.toString(), 'Ready');
        expect(
          TranslatorStatus.translating.toString(),
          'Live translation active',
        );
        expect(TranslatorStatus.error.toString(), 'Error');
      });

      test('every status should have a non-empty display name', () {
        for (final status in TranslatorStatus.values) {
          expect(
            status.displayName.isNotEmpty,
            isTrue,
            reason: '$status should have a non-empty display name',
          );
        }
      });
    });

    group('Enum Parsing', () {
      test('should parse enum values from string names', () {
        expect(TranslatorStatus.values.byName('ready'), TranslatorStatus.ready);
        expect(
          TranslatorStatus.values.byName('translating'),
          TranslatorStatus.translating,
        );
        expect(TranslatorStatus.values.byName('error'), TranslatorStatus.error);
      });

      test('should throw ArgumentError for invalid status names', () {
        expect(
          () => TranslatorStatus.values.byName('invalid'),
          throwsArgumentError,
        );
      });

      test('should support round-trip name serialization', () {
        for (final status in TranslatorStatus.values) {
          expect(TranslatorStatus.values.byName(status.name), status);
        }
      });
    });
  });
}
