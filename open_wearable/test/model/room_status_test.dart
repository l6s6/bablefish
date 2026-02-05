import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';

/// Unit tests for the [RoomStatus] enum.
///
/// These tests verify the correct behavior of:
/// - Enum values and their count
/// - Enum value names and string representation
/// - Enum parsing from strings
/// - State transitions and logic
/// - Documentation compliance
void main() {
  /// Test group for the RoomStatus enum.
  group('RoomStatus Enum', () {
    /// Tests for enum values and properties.
    group('Enum Values', () {
      /// Verifies that the enum has exactly two status values.
      test('should have exactly two status values', () {
        expect(RoomStatus.values.length, 2);
      });

      /// Verifies that both expected status values are present.
      test('should contain both waiting and connected status values', () {
        expect(RoomStatus.values, contains(RoomStatus.waiting));
        expect(RoomStatus.values, contains(RoomStatus.connected));
      });

      /// Verifies the order of enum values.
      test('should have waiting as first and connected as second value', () {
        expect(RoomStatus.values.first, RoomStatus.waiting);
        expect(RoomStatus.values.last, RoomStatus.connected);
        expect(RoomStatus.values[0], RoomStatus.waiting);
        expect(RoomStatus.values[1], RoomStatus.connected);
      });
    });

    /// Tests for enum name properties and string representation.
    group('Enum Names', () {
      /// Verifies that enum values have correct string names.
      test('should have correct string names for enum values', () {
        expect(RoomStatus.waiting.name, 'waiting');
        expect(RoomStatus.connected.name, 'connected');
      });

      /// Verifies that toString() returns the correct string representation.
      test('should return correct toString representation', () {
        expect(RoomStatus.waiting.toString(), 'RoomStatus.waiting');
        expect(RoomStatus.connected.toString(), 'RoomStatus.connected');
      });
    });

    /// Tests for enum parsing and lookup functionality.
    group('Enum Parsing', () {
      /// Verifies that enum values can be parsed from string names.
      test('should parse enum values from string names correctly', () {
        expect(RoomStatus.values.byName('waiting'), RoomStatus.waiting);
        expect(RoomStatus.values.byName('connected'), RoomStatus.connected);
      });

      /// Verifies that parsing throws an error for invalid status names.
      test('should throw ArgumentError for invalid status names', () {
        expect(
          () => RoomStatus.values.byName('invalid'),
          throwsArgumentError,
        );
        expect(
          () => RoomStatus.values.byName(''),
          throwsArgumentError,
        );
        expect(
          () => RoomStatus.values.byName('WAITING'),
          throwsArgumentError,
        );
        expect(
          () => RoomStatus.values.byName('disconnected'),
          throwsArgumentError,
        );
      });
    });

    /// Tests for enum comparison and equality.
    group('Enum Comparison', () {
      /// Verifies that enum values can be compared for equality.
      test('should support equality comparison', () {
        const status1 = RoomStatus.waiting;
        const status2 = RoomStatus.waiting;
        const status3 = RoomStatus.connected;

        expect(status1, equals(status2));
        expect(status1, isNot(equals(status3)));
        expect(status2, isNot(equals(status3)));
      });

      /// Verifies that enum values have consistent hash codes.
      test('should have consistent hash codes', () {
        const status1 = RoomStatus.waiting;
        const status2 = RoomStatus.waiting;

        expect(status1.hashCode, equals(status2.hashCode));
      });
    });

    /// Tests for enum usage in collections and data structures.
    group('Collection Usage', () {
      /// Verifies that enum values work correctly in Set collections.
      test('should work correctly in Set collections', () {
        final statusSet = <RoomStatus>{
          RoomStatus.waiting,
          RoomStatus.connected,
          RoomStatus.waiting, // Duplicate
        };

        expect(statusSet.length, 2); // Duplicates should be removed
        expect(statusSet, contains(RoomStatus.waiting));
        expect(statusSet, contains(RoomStatus.connected));
      });

      /// Verifies that enum values can be used as map keys.
      test('should work as map keys', () {
        final statusDescriptions = <RoomStatus, String>{
          RoomStatus.waiting:
              'The room has been created by a host and is waiting for a guest to join.',
          RoomStatus.connected:
              'A guest has joined and both users are actively connected.',
        };

        expect(
          statusDescriptions[RoomStatus.waiting],
          contains('waiting for a guest to join'),
        );
        expect(
          statusDescriptions[RoomStatus.connected],
          contains('both users are actively connected'),
        );
      });

      /// Verifies that enum values can be used in List operations.
      test('should work correctly in List operations', () {
        final statusList = [RoomStatus.waiting, RoomStatus.connected];

        expect(statusList.contains(RoomStatus.waiting), true);
        expect(statusList.contains(RoomStatus.connected), true);
        expect(statusList.indexOf(RoomStatus.waiting), 0);
        expect(statusList.indexOf(RoomStatus.connected), 1);
      });
    });

    /// Tests for state transition logic and validation.
    group('State Transition Logic', () {
      /// Verifies logical state transition from waiting to connected.
      test('should represent logical room state progression', () {
        // A room typically starts in waiting state
        const initialState = RoomStatus.waiting;
        expect(initialState, RoomStatus.waiting);

        // And transitions to connected when a guest joins
        const afterGuestJoins = RoomStatus.connected;
        expect(afterGuestJoins, RoomStatus.connected);

        // The states should be different
        expect(initialState, isNot(equals(afterGuestJoins)));
      });

      /// Verifies that all states can be enumerated for validation.
      test('should allow enumeration of all possible states', () {
        final allStates = RoomStatus.values.toList();

        expect(allStates, hasLength(2));
        expect(
          allStates,
          containsAll([RoomStatus.waiting, RoomStatus.connected]),
        );
      });
    });

    /// Tests for enum index values and ordering.
    group('Index Values', () {
      /// Verifies that enum values have correct index values.
      test('should have correct index values', () {
        expect(RoomStatus.waiting.index, 0);
        expect(RoomStatus.connected.index, 1);
      });

      /// Verifies index-based comparison works correctly.
      test('should support index-based comparison', () {
        expect(RoomStatus.waiting.index < RoomStatus.connected.index, true);
        expect(RoomStatus.connected.index > RoomStatus.waiting.index, true);
      });
    });

    /// Tests for enum serialization scenarios.
    group('Serialization Support', () {
      /// Verifies that enum names are suitable for JSON serialization.
      test('should provide names suitable for JSON serialization', () {
        final waitingJson = RoomStatus.waiting.name;
        final connectedJson = RoomStatus.connected.name;

        expect(waitingJson, 'waiting');
        expect(connectedJson, 'connected');

        // Names should be simple strings without special characters
        expect(waitingJson.contains(' '), false);
        expect(connectedJson.contains(' '), false);
      });

      /// Verifies that enum values can be reconstructed from names.
      test('should support round-trip serialization', () {
        for (final status in RoomStatus.values) {
          final serializedName = status.name;
          final deserializedStatus = RoomStatus.values.byName(serializedName);
          expect(deserializedStatus, equals(status));
        }
      });
    });
  });
}
