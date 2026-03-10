import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';

/// Unit tests for the [Languages] enum and [LanguageCode] extension.
void main() {
  group('Languages Enum', () {
    group('Enum Values', () {
      test('should have correct number of language values', () {
        expect(Languages.values.length, 23);
      });

      test('should contain all expected language values', () {
        const expected = [
          Languages.arabic,
          Languages.bangla,
          Languages.chinese,
          Languages.danish,
          Languages.dutch,
          Languages.english,
          Languages.filipino,
          Languages.french,
          Languages.german,
          Languages.greek,
          Languages.hindi,
          Languages.italian,
          Languages.japanese,
          Languages.korean,
          Languages.persian,
          Languages.portuguese,
          Languages.russian,
          Languages.spanish,
          Languages.tamil,
          Languages.thai,
          Languages.turkish,
          Languages.ukrainian,
          Languages.vietnamese,
        ];
        expect(Languages.values, expected);
      });
    });

    group('Enum Parsing', () {
      test('should parse enum values from string names correctly', () {
        expect(Languages.values.byName('english'), Languages.english);
        expect(Languages.values.byName('german'), Languages.german);
        expect(Languages.values.byName('french'), Languages.french);
      });

      test('should throw ArgumentError for invalid language names', () {
        expect(() => Languages.values.byName('invalid'), throwsArgumentError);
        expect(() => Languages.values.byName('ENGLISH'), throwsArgumentError);
      });
    });
  });

  group('LanguageCode Extension', () {
    test('should return correct LT API codes for all languages', () {
      const expectedCodes = {
        Languages.arabic: 'ar',
        Languages.bangla: 'bn',
        Languages.chinese: 'zh',
        Languages.danish: 'da',
        Languages.dutch: 'nl',
        Languages.english: 'en',
        Languages.filipino: 'fil',
        Languages.french: 'fr',
        Languages.german: 'de',
        Languages.greek: 'el',
        Languages.hindi: 'hi',
        Languages.italian: 'it',
        Languages.japanese: 'ja',
        Languages.korean: 'ko',
        Languages.persian: 'fa',
        Languages.portuguese: 'pt',
        Languages.russian: 'ru',
        Languages.spanish: 'es',
        Languages.tamil: 'ta',
        Languages.thai: 'th',
        Languages.turkish: 'tr',
        Languages.ukrainian: 'uk',
        Languages.vietnamese: 'vi',
      };

      for (final entry in expectedCodes.entries) {
        expect(
          entry.key.languageCode,
          entry.value,
          reason: '${entry.key} should map to ${entry.value}',
        );
      }
    });

    test('every language should have a non-empty language code', () {
      for (final language in Languages.values) {
        expect(
          language.languageCode.isNotEmpty,
          isTrue,
          reason: '$language should have a non-empty language code',
        );
      }
    });

    test('every language should have a unique language code', () {
      final codes = Languages.values.map((l) => l.languageCode).toList();
      expect(
        codes.toSet().length,
        codes.length,
        reason: 'All language codes should be unique',
      );
    });
  });
}
