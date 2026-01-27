import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';

/// Unit tests for the [Languages] enum.
///
/// These tests verify the correct behavior of:
/// - Enum values and their count
/// - Enum value names and string representation
/// - Enum parsing from strings
/// - Enum ordering and specific values
void main() {
  /// Test group for the Languages enum.
  group('Languages Enum', () {
    /// Tests for enum values and properties.
    group('Enum Values', () {
      /// Verifies that all expected languages are present in the enum.
      test('should contain all expected language values', () {
        const expectedLanguages = [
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

        expect(Languages.values, expectedLanguages);
      });

      /// Verifies that the enum has the expected number of values.
      test('should have correct number of language values', () {
        expect(Languages.values.length, 23);
      });

      /// Verifies that English is included as a language option.
      test('should contain English as a language option', () {
        expect(Languages.values, contains(Languages.english));
      });

      /// Verifies that German is included as a language option.
      test('should contain German as a language option', () {
        expect(Languages.values, contains(Languages.german));
      });
    });

    /// Tests for enum name properties and string representation.
    group('Enum Names', () {
      /// Verifies that enum values have correct string names.
      test('should have correct string names for enum values', () {
        expect(Languages.english.name, 'english');
        expect(Languages.german.name, 'german');
        expect(Languages.french.name, 'french');
        expect(Languages.spanish.name, 'spanish');
        expect(Languages.chinese.name, 'chinese');
        expect(Languages.japanese.name, 'japanese');
        expect(Languages.arabic.name, 'arabic');
      });

      /// Verifies that toString() returns the correct string representation.
      test('should return correct toString representation', () {
        expect(Languages.english.toString(), 'Languages.english');
        expect(Languages.german.toString(), 'Languages.german');
        expect(Languages.french.toString(), 'Languages.french');
      });
    });

    /// Tests for enum parsing and lookup functionality.
    group('Enum Parsing', () {
      /// Verifies that enum values can be parsed from string names.
      test('should parse enum values from string names correctly', () {
        expect(Languages.values.byName('english'), Languages.english);
        expect(Languages.values.byName('german'), Languages.german);
        expect(Languages.values.byName('french'), Languages.french);
        expect(Languages.values.byName('spanish'), Languages.spanish);
        expect(Languages.values.byName('chinese'), Languages.chinese);
      });

      /// Verifies that parsing throws an error for invalid language names.
      test('should throw ArgumentError for invalid language names', () {
        expect(
          () => Languages.values.byName('invalid'),
          throwsArgumentError,
        );
        expect(
          () => Languages.values.byName(''),
          throwsArgumentError,
        );
        expect(
          () => Languages.values.byName('ENGLISH'),
          throwsArgumentError,
        );
      });
    });

    /// Tests for enum ordering and specific value checks.
    group('Enum Ordering', () {
      /// Verifies that Arabic is the first enum value.
      test('should have Arabic as the first language', () {
        expect(Languages.values.first, Languages.arabic);
      });

      /// Verifies that Vietnamese is the last enum value.
      test('should have Vietnamese as the last language', () {
        expect(Languages.values.last, Languages.vietnamese);
      });

      /// Verifies that English appears at the expected index.
      test('should have English at the correct index', () {
        expect(Languages.values.indexOf(Languages.english), 5);
      });

      /// Verifies that German appears at the expected index.
      test('should have German at the correct index', () {
        expect(Languages.values.indexOf(Languages.german), 8);
      });
    });

    /// Tests for specific language groups and coverage.
    group('Language Coverage', () {
      /// Verifies that major European languages are included.
      test('should include major European languages', () {
        const europeanLanguages = [
          Languages.english,
          Languages.german,
          Languages.french,
          Languages.spanish,
          Languages.italian,
          Languages.portuguese,
          Languages.dutch,
          Languages.danish,
          Languages.greek,
          Languages.russian,
          Languages.turkish,
          Languages.ukrainian,
        ];

        for (final lang in europeanLanguages) {
          expect(Languages.values, contains(lang));
        }
      });

      /// Verifies that major Asian languages are included.
      test('should include major Asian languages', () {
        const asianLanguages = [
          Languages.chinese,
          Languages.japanese,
          Languages.korean,
          Languages.hindi,
          Languages.bangla,
          Languages.thai,
          Languages.vietnamese,
          Languages.filipino,
          Languages.persian,
        ];

        for (final lang in asianLanguages) {
          expect(Languages.values, contains(lang));
        }
      });

      /// Verifies that Arabic and Tamil are included.
      test('should include Arabic and Tamil', () {
        expect(Languages.values, contains(Languages.arabic));
        expect(Languages.values, contains(Languages.tamil));
      });
    });
  });
}
