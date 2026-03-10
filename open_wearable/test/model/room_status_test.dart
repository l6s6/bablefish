import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';

/// Unit tests for the [RoomStatus] enum.
void main() {
  group('RoomStatus Enum', () {
    group('Enum Values', () {
      test('should have exactly two status values', () {
        expect(RoomStatus.values.length, 2);
      });

      test('should contain waiting and connected', () {
        expect(RoomStatus.values, contains(RoomStatus.waiting));
        expect(RoomStatus.values, contains(RoomStatus.connected));
      });
    });

    group('Enum Names and Parsing', () {
      test('should have correct string names', () {
        expect(RoomStatus.waiting.name, 'waiting');
        expect(RoomStatus.connected.name, 'connected');
      });

      test('should parse from string names', () {
        expect(RoomStatus.values.byName('waiting'), RoomStatus.waiting);
        expect(RoomStatus.values.byName('connected'), RoomStatus.connected);
      });

      test('should throw ArgumentError for invalid status names', () {
        expect(() => RoomStatus.values.byName('invalid'), throwsArgumentError);
        expect(() => RoomStatus.values.byName('WAITING'), throwsArgumentError);
      });

      test('should support round-trip serialization', () {
        for (final status in RoomStatus.values) {
          expect(RoomStatus.values.byName(status.name), status);
        }
      });
    });
  });
}
