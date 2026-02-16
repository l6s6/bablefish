import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';

/// Unit tests for the [RoomData] model class.
///
/// These tests verify the correct behavior of:
/// - Object construction with required and optional fields
/// - Getter methods for all properties
/// - Setter methods for mutable properties (guest, status)
/// - JSON serialization and deserialization (toJson/fromJson)
/// - Error handling for invalid or missing data
void main() {
  /// Test group for the RoomData model class.
  group('RoomData Model', () {
    late User testHost;
    late User testGuest;
    late RoomData testRoomData;

    /// Sets up the test fixtures before each test.
    /// Creates sample User objects for host and guest, and a RoomData object.
    setUp(() {
      testHost = const User(
        userId: 'host-123',
        username: 'HostUser',
        ltToken: 'testToken',
        allowRecording: true,
        language: Languages.english,
        ttsVolume: 80,
      );

      testGuest = const User(
        userId: 'guest-456',
        username: 'GuestUser',
        ltToken: 'testToken',
        allowRecording: true,
        language: Languages.german,
        ttsVolume: 70,
      );

      testRoomData = RoomData(
        host: testHost,
        roomCode: RoomCodes.berlin,
        hostSessionId: 'host-session-123',
        guestSessionId: 'guest-session-456',
        guest: testGuest,
        status: RoomStatus.connected,
      );
    });

    /// Tests for the constructor and getter methods.
    group('Constructor and Getters', () {
      /// Verifies that a RoomData is created with all fields
      /// and that all getters return the expected values.
      test('should create a RoomData with all fields', () {
        expect(testRoomData.host, testHost);
        expect(testRoomData.guest, testGuest);
        expect(testRoomData.hostSessionId, 'host-session-123');
        expect(testRoomData.guestSessionId, 'guest-session-456');
        expect(testRoomData.roomCode, RoomCodes.berlin);
        expect(testRoomData.status, RoomStatus.connected);
      });

      /// Verifies that a RoomData can be created with only the required fields,
      /// with optional fields defaulting to null or RoomStatus.waiting.
      test('should create a RoomData with minimal fields', () {
        final minimalRoom = RoomData(
          host: testHost,
          roomCode: RoomCodes.tokyo,
        );

        expect(minimalRoom.host, testHost);
        expect(minimalRoom.guest, null);
        expect(minimalRoom.hostSessionId, null);
        expect(minimalRoom.guestSessionId, null);
        expect(minimalRoom.roomCode, RoomCodes.tokyo);
        expect(minimalRoom.status, RoomStatus.waiting);
      });

      /// Verifies that the default status for a new room is RoomStatus.waiting.
      test('should have default status as waiting', () {
        final waitingRoom = RoomData(
          host: testHost,
          roomCode: RoomCodes.paris,
        );

        expect(waitingRoom.status, RoomStatus.waiting);
      });
    });

    /// Tests for setter methods (guest and status are mutable).
    group('Setters', () {
      /// Verifies that the guest setter allows assigning a guest to a room.
      test('should allow setting guest', () {
        final room = RoomData(
          host: testHost,
          roomCode: RoomCodes.london,
        );

        expect(room.guest, null);

        room.guest = testGuest;

        expect(room.guest, testGuest);
        expect(room.guest?.userId, 'guest-456');
        expect(room.guest?.username, 'GuestUser');
      });

      /// Verifies that the status setter allows changing the room status.
      test('should allow setting status', () {
        final room = RoomData(
          host: testHost,
          roomCode: RoomCodes.newYork,
        );

        expect(room.status, RoomStatus.waiting);

        room.status = RoomStatus.connected;

        expect(room.status, RoomStatus.connected);
      });

      /// Verifies that the guest setter allows setting guest back to null.
      test('should allow setting guest to null', () {
        final room = RoomData(
          host: testHost,
          roomCode: RoomCodes.sydney,
          guest: testGuest,
        );

        expect(room.guest, testGuest);

        room.guest = null;

        expect(room.guest, null);
      });
    });

    /// Tests for JSON serialization (toJson) and deserialization (fromJson).
    group('JSON Serialization', () {
      /// Verifies that toJson returns a map with all properties correctly serialized,
      /// including nested User objects and enum values converted to strings.
      test('toJson should return correct map with all fields', () {
        final json = testRoomData.toJson();

        expect(json['hostUserId'], 'host-123');
        expect(json['hostUsername'], 'HostUser');
        expect(json['hostLanguage'], 'english');
        expect(json['hostSessionId'], 'host-session-123');
        expect(json['hostVolume'], 80);
        expect(json['guestUserId'], 'guest-456');
        expect(json['guestUsername'], 'GuestUser');
        expect(json['guestLanguage'], 'german');
        expect(json['guestVolume'], 70);
        expect(json['guestSessionId'], 'guest-session-456');
        expect(json['roomCode'], 'berlin');
        expect(json['status'], 'connected');
      });

      /// Verifies that toJson correctly handles null guest fields.
      test('toJson should handle null guest', () {
        final roomWithoutGuest = RoomData(
          host: testHost,
          roomCode: RoomCodes.munich,
        );

        final json = roomWithoutGuest.toJson();

        expect(json['guestUserId'], null);
        expect(json['guestUsername'], null);
        expect(json['guestLanguage'], null);
        expect(json['guestVolume'], null);
        expect(json['guestSessionId'], null);
      });

      /// Verifies that fromJson correctly parses a JSON map and creates
      /// a RoomData object with all properties set correctly.
      test('fromJson should create correct RoomData with all fields', () {
        final json = {
          'hostUserId': 'json-host-id',
          'hostUsername': 'JSONHost',
          'hostLanguage': 'french',
          'hostSessionId': 'json-host-session',
          'hostVolume': 85,
          'guestUserId': 'json-guest-id',
          'guestUsername': 'JSONGuest',
          'guestLanguage': 'spanish',
          'guestVolume': 75,
          'guestSessionId': 'json-guest-session',
          'roomCode': 'tokyo',
          'status': 'connected',
        };

        final roomData = RoomData.fromJson(json);

        expect(roomData.host.userId, 'json-host-id');
        expect(roomData.host.username, 'JSONHost');
        expect(roomData.host.language, Languages.french);
        expect(roomData.host.ttsVolume, 85);
        expect(roomData.hostSessionId, 'json-host-session');
        expect(roomData.guest?.userId, 'json-guest-id');
        expect(roomData.guest?.username, 'JSONGuest');
        expect(roomData.guest?.language, Languages.spanish);
        expect(roomData.guest?.ttsVolume, 75);
        expect(roomData.guestSessionId, 'json-guest-session');
        expect(roomData.roomCode, RoomCodes.tokyo);
        expect(roomData.status, RoomStatus.connected);
      });

      /// Verifies that fromJson correctly handles null guest fields in the JSON.
      test('fromJson should handle null guest fields', () {
        final json = {
          'hostUserId': 'host-only-id',
          'hostUsername': 'HostOnly',
          'hostLanguage': 'english',
          'hostVolume': 80,
          'guestUserId': null,
          'roomCode': 'paris',
          'status': 'waiting',
        };

        final roomData = RoomData.fromJson(json);

        expect(roomData.host.userId, 'host-only-id');
        expect(roomData.guest, null);
        expect(roomData.status, RoomStatus.waiting);
      });

      /// Verifies that fromJson uses default values when enum names are invalid.
      test('fromJson should use default values for invalid enums', () {
        final json = {
          'hostUserId': 'test-host',
          'hostUsername': 'TestHost',
          'hostLanguage': 'invalidLanguage',
          'hostVolume': 80,
          'roomCode': 'invalidCity',
          'status': 'invalidStatus',
        };

        final roomData = RoomData.fromJson(json);

        expect(roomData.host.language, Languages.english);
        expect(roomData.roomCode, RoomCodes.berlin);
        expect(roomData.status, RoomStatus.waiting);
      });

      /// Verifies that fromJson throws a FormatException when required
      /// hostUserId field is missing from the JSON.
      test('fromJson should throw FormatException for missing hostUserId', () {
        final json = {
          'hostUsername': 'NoIdHost',
          'hostLanguage': 'english',
        };

        expect(
          () => RoomData.fromJson(json),
          throwsA(isA<FormatException>()),
        );
      });

      /// Verifies that serialization is reversible: toJson followed by fromJson
      /// should produce a RoomData with identical values.
      test('toJson and fromJson should be reversible', () {
        final json = testRoomData.toJson();
        final reconstructedRoom = RoomData.fromJson(json);

        expect(reconstructedRoom.host.userId, testRoomData.host.userId);
        expect(reconstructedRoom.host.username, testRoomData.host.username);
        expect(reconstructedRoom.host.language, testRoomData.host.language);
        expect(reconstructedRoom.host.ttsVolume, testRoomData.host.ttsVolume);
        expect(reconstructedRoom.hostSessionId, testRoomData.hostSessionId);
        expect(reconstructedRoom.guest?.userId, testRoomData.guest?.userId);
        expect(reconstructedRoom.guest?.username, testRoomData.guest?.username);
        expect(reconstructedRoom.guestSessionId, testRoomData.guestSessionId);
        expect(reconstructedRoom.roomCode, testRoomData.roomCode);
        expect(reconstructedRoom.status, testRoomData.status);
      });

      /// Verifies that fromJson assigns default volume (80) when guestVolume is missing.
      test('fromJson should handle guest with default volume', () {
        final json = {
          'hostUserId': 'host-id',
          'hostUsername': 'Host',
          'hostLanguage': 'english',
          'hostVolume': 80,
          'guestUserId': 'guest-id',
          'guestUsername': 'Guest',
          'guestLanguage': 'german',
          // guestVolume is missing
          'roomCode': 'berlin',
          'status': 'connected',
        };

        final roomData = RoomData.fromJson(json);

        expect(roomData.guest?.ttsVolume, 80);
      });

      /// Verifies that fromJson assigns empty string when guestUsername is missing.
      test('fromJson should handle guest with empty username', () {
        final json = {
          'hostUserId': 'host-id',
          'hostUsername': 'Host',
          'hostLanguage': 'english',
          'hostVolume': 80,
          'guestUserId': 'guest-id',
          // guestUsername is missing
          'guestLanguage': 'german',
          'guestVolume': 70,
          'roomCode': 'berlin',
          'status': 'connected',
        };

        final roomData = RoomData.fromJson(json);

        expect(roomData.guest?.username, '');
      });
    });

    /// Tests for different room code variations.
    group('Room Code Variations', () {
      /// Verifies that RoomData works correctly with various room codes
      /// and that they serialize/deserialize properly.
      test('should work with various room codes', () {
        final roomCodesToTest = [
          RoomCodes.amsterdam,
          RoomCodes.tokyo,
          RoomCodes.newYork,
          RoomCodes.sydney,
          RoomCodes.cairo,
        ];

        for (final code in roomCodesToTest) {
          final room = RoomData(
            host: testHost,
            roomCode: code,
          );

          expect(room.roomCode, code);

          final json = room.toJson();
          expect(json['roomCode'], code.name);

          final reconstructed = RoomData.fromJson(json);
          expect(reconstructed.roomCode, code);
        }
      });
    });
  });
}
