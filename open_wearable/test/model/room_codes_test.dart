import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';

/// Unit tests for the [RoomCodes] enum.
///
/// These tests verify the correct behavior of:
/// - Enum values and their count
/// - Enum value names and string representation
/// - Enum parsing from strings
/// - Geographic distribution of cities
/// - Specific city presence by continent
void main() {
  /// Test group for the RoomCodes enum.
  group('RoomCodes Enum', () {
    /// Tests for enum values and properties.
    group('Enum Values', () {
      /// Verifies that the enum has the expected number of room codes.
      test('should have correct number of room code values', () {
        expect(RoomCodes.values.length, 47);
      });

      /// Verifies that specific major cities are present.
      test('should contain major world cities', () {
        const majorCities = [
          RoomCodes.london,
          RoomCodes.newyork,
          RoomCodes.tokyo,
          RoomCodes.paris,
          RoomCodes.berlin,
          RoomCodes.sydney,
        ];

        for (final city in majorCities) {
          expect(RoomCodes.values, contains(city));
        }
      });

      /// Verifies that Berlin is included as a room code.
      test('should contain Berlin as a room code', () {
        expect(RoomCodes.values, contains(RoomCodes.berlin));
      });
    });

    /// Tests for enum name properties and string representation.
    group('Enum Names', () {
      /// Verifies that enum values have correct string names.
      test('should have correct string names for enum values', () {
        expect(RoomCodes.berlin.name, 'berlin');
        expect(RoomCodes.london.name, 'london');
        expect(RoomCodes.newyork.name, 'newyork');
        expect(RoomCodes.tokyo.name, 'tokyo');
        expect(RoomCodes.paris.name, 'paris');
        expect(RoomCodes.sydney.name, 'sydney');
      });

      /// Verifies that toString() returns the correct string representation.
      test('should return correct toString representation', () {
        expect(RoomCodes.berlin.toString(), 'RoomCodes.berlin');
        expect(RoomCodes.london.toString(), 'RoomCodes.london');
        expect(RoomCodes.newyork.toString(), 'RoomCodes.newyork');
      });
    });

    /// Tests for enum parsing and lookup functionality.
    group('Enum Parsing', () {
      /// Verifies that enum values can be parsed from string names.
      test('should parse enum values from string names correctly', () {
        expect(RoomCodes.values.byName('berlin'), RoomCodes.berlin);
        expect(RoomCodes.values.byName('london'), RoomCodes.london);
        expect(RoomCodes.values.byName('newyork'), RoomCodes.newyork);
        expect(RoomCodes.values.byName('tokyo'), RoomCodes.tokyo);
        expect(RoomCodes.values.byName('paris'), RoomCodes.paris);
      });

      /// Verifies that parsing throws an error for invalid city names.
      test('should throw ArgumentError for invalid city names', () {
        expect(
          () => RoomCodes.values.byName('invalidcity'),
          throwsArgumentError,
        );
        expect(
          () => RoomCodes.values.byName(''),
          throwsArgumentError,
        );
        expect(
          () => RoomCodes.values.byName('BERLIN'),
          throwsArgumentError,
        );
      });
    });

    /// Tests for geographic distribution of cities.
    group('Geographic Distribution', () {
      /// Verifies that European cities are well represented.
      test('should include major European cities', () {
        const europeanCities = [
          RoomCodes.amsterdam,
          RoomCodes.athens,
          RoomCodes.berlin,
          RoomCodes.brussels,
          RoomCodes.budapest,
          RoomCodes.dublin,
          RoomCodes.hamburg,
          RoomCodes.helsinki,
          RoomCodes.lisbon,
          RoomCodes.london,
          RoomCodes.madrid,
          RoomCodes.moscow,
          RoomCodes.munich,
          RoomCodes.oslo,
          RoomCodes.paris,
          RoomCodes.prague,
          RoomCodes.rome,
          RoomCodes.stockholm,
          RoomCodes.vienna,
          RoomCodes.warsaw,
          RoomCodes.zurich,
        ];

        for (final city in europeanCities) {
          expect(RoomCodes.values, contains(city));
        }
        expect(europeanCities.length, 21);
      });

      /// Verifies that American cities are represented.
      test('should include cities from the Americas', () {
        const americanCities = [
          RoomCodes.buenosaires,
          RoomCodes.chicago,
          RoomCodes.havana,
          RoomCodes.lima,
          RoomCodes.losangeles,
          RoomCodes.mexicocity,
          RoomCodes.newyork,
          RoomCodes.rio,
          RoomCodes.santiago,
          RoomCodes.toronto,
          RoomCodes.washington,
        ];

        for (final city in americanCities) {
          expect(RoomCodes.values, contains(city));
        }
        expect(americanCities.length, 11);
      });

      /// Verifies that Asian cities are represented.
      test('should include major Asian cities', () {
        const asianCities = [
          RoomCodes.bangkok,
          RoomCodes.beijing,
          RoomCodes.dubai,
          RoomCodes.istanbul,
          RoomCodes.jakarta,
          RoomCodes.mumbai,
          RoomCodes.seoul,
          RoomCodes.shanghai,
          RoomCodes.singapore,
          RoomCodes.tokyo,
        ];

        for (final city in asianCities) {
          expect(RoomCodes.values, contains(city));
        }
        expect(asianCities.length, 10);
      });

      /// Verifies that African cities are represented.
      test('should include African cities', () {
        const africanCities = [
          RoomCodes.cairo,
          RoomCodes.casablanca,
          RoomCodes.capetown,
          RoomCodes.lagos,
          RoomCodes.nairobi,
        ];

        for (final city in africanCities) {
          expect(RoomCodes.values, contains(city));
        }
        expect(africanCities.length, 5);
      });

      /// Verifies that Oceanic cities are represented.
      test('should include Oceanic cities', () {
        const oceanicCities = [
          RoomCodes.auckland,
          RoomCodes.melbourne,
          RoomCodes.sydney,
        ];

        for (final city in oceanicCities) {
          expect(RoomCodes.values, contains(city));
        }
        expect(oceanicCities.length, 3);
      });
    });

    /// Tests for enum ordering and specific position checks.
    group('Enum Ordering', () {
      /// Verifies that Amsterdam is the first enum value.
      test('should have Amsterdam as the first room code', () {
        expect(RoomCodes.values.first, RoomCodes.amsterdam);
      });

      /// Verifies that Sydney is the last enum value.
      test('should have Sydney as the last room code', () {
        expect(RoomCodes.values.last, RoomCodes.sydney);
      });

      /// Verifies that Berlin appears early in the European section.
      test('should have Berlin in the European section', () {
        final berlinIndex = RoomCodes.values.indexOf(RoomCodes.berlin);
        expect(berlinIndex, lessThan(21)); // Should be in European section
      });
    });

    /// Tests for phonetic distinctness and diversity.
    group('Phonetic Distinctness', () {
      /// Verifies that room codes provide phonetic diversity.
      test('should provide diverse first letters for phonetic distinctness',
          () {
        final firstLetters =
            RoomCodes.values.map((city) => city.name[0].toLowerCase()).toSet();

        // Should have good diversity in first letters
        expect(firstLetters.length, greaterThan(15));
      });

      /// Verifies that city names have different lengths for variety.
      test('should have varying city name lengths', () {
        final nameLengths =
            RoomCodes.values.map((city) => city.name.length).toSet();

        // Should have variety in name lengths
        expect(nameLengths.length, greaterThan(5));
      });
    });

    /// Tests for specific use cases and functionality.
    group('Use Case Tests', () {
      /// Verifies that enum values can be used in collections.
      test('should work correctly in Set collections', () {
        final citySet = <RoomCodes>{
          RoomCodes.berlin,
          RoomCodes.london,
          RoomCodes.paris,
          RoomCodes.berlin, // Duplicate
        };

        expect(citySet.length, 3); // Duplicates should be removed
        expect(citySet, contains(RoomCodes.berlin));
        expect(citySet, contains(RoomCodes.london));
        expect(citySet, contains(RoomCodes.paris));
      });

      /// Verifies that enum values can be compared for equality.
      test('should support equality comparison', () {
        const city1 = RoomCodes.berlin;
        const city2 = RoomCodes.berlin;
        const city3 = RoomCodes.london;

        expect(city1, equals(city2));
        expect(city1, isNot(equals(city3)));
      });

      /// Verifies that enum values can be used as map keys.
      test('should work as map keys', () {
        final cityMap = <RoomCodes, String>{
          RoomCodes.berlin: 'Germany',
          RoomCodes.london: 'United Kingdom',
          RoomCodes.paris: 'France',
        };

        expect(cityMap[RoomCodes.berlin], 'Germany');
        expect(cityMap[RoomCodes.london], 'United Kingdom');
        expect(cityMap[RoomCodes.paris], 'France');
      });
    });
  });
}
