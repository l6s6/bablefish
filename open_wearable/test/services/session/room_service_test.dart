import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/session/room_service.dart';

/// Mock classes
class MockFirebaseDatabase extends Mock implements FirebaseDatabase {}
class MockDatabaseReference extends Mock implements DatabaseReference {}
class MockDataSnapshot extends Mock implements DataSnapshot {}
class MockOnDisconnect extends Mock implements OnDisconnect {}
class MockDatabaseEvent extends Mock implements DatabaseEvent {}

/// Unit tests for the [RoomService] class.
void main() {
  /// Test group for the Room Service.
  group('room service', () {
    late RoomService roomService;
    late MockFirebaseDatabase mockDatabase;
    late MockDatabaseReference mockRef;
    late MockDataSnapshot mockSnapshot;
    late MockOnDisconnect mockOnDisconnect;

    final testUser = User(
      userId: 'user_123',
      username: 'TestUser',
      ltToken: 'testToken',
      language: Languages.german,
      ttsVolume: 80,
      allowRecording: true,
    );

    final testGuest = User(
      userId: 'guest_456',
      username: 'GuestUser',
      ltToken: 'testToken2',
      language: Languages.english,
      ttsVolume: 80,
      allowRecording: false,
    );

    setUp(() {
      mockDatabase = MockFirebaseDatabase();
      mockRef = MockDatabaseReference();
      mockSnapshot = MockDataSnapshot();
      mockOnDisconnect = MockOnDisconnect();


      roomService = RoomService(testingDB: mockDatabase);

      when(() => mockDatabase.ref(any())).thenReturn(mockRef);
      when(() => mockRef.onDisconnect()).thenReturn(mockOnDisconnect);

      when(() => mockOnDisconnect.remove()).thenAnswer((_) async => {});
      when(() => mockOnDisconnect.update(any())).thenAnswer((_) async => {});
      when(() => mockOnDisconnect.cancel()).thenAnswer((_) async => {});
    });

    /// Tests for the creatRoom method.
    group('createRoom', () {
      test('Successful creation of a room', () async {
        when(() => mockRef.get()).thenAnswer((_) async => mockSnapshot);
        when(() => mockSnapshot.exists).thenReturn(false);
        when(() => mockRef.set(any())).thenAnswer((_) async => {});

        final result = await roomService.createRoom(testUser);

        expect(result, isNotNull);
        expect(result!.host.userId, testUser.userId);
        verify(() => mockRef.set(any())).called(1);
      });

      test('Give back null when all rooms are full)', () async {
        when(() => mockRef.get()).thenAnswer((_) async => mockSnapshot);
        when(() => mockSnapshot.exists).thenReturn(true);

        final result = await roomService.createRoom(testUser);

        expect(result, isNull);
      });

      test('Exception handling)', () async {
        when(() => mockRef.get()).thenThrow(Exception('Firebase Error'));

        final result = await roomService.createRoom(testUser);

        expect(result, isNull);
      });
    });

    /// Tests for the joinRoom method.
    group('joinRoom', () {
      test('Join successful when status "waiting"', () async {
        final roomData = RoomData(host: testUser, roomCode: RoomCodes.heidelberg);
        roomData.status = RoomStatus.waiting;

        when(() => mockRef.get()).thenAnswer((_) async => mockSnapshot);
        when(() => mockSnapshot.exists).thenReturn(true);
        when(() => mockSnapshot.value).thenReturn(roomData.toJson());
        when(() => mockRef.update(any())).thenAnswer((_) async => {});

        final result = await roomService.joinRoom(testGuest, RoomCodes.heidelberg);

        expect(result!.status, RoomStatus.connected);
        expect(result.guest?.userId, testGuest.userId);
      });

      test('Join not granted when already "connected"', () async {
        when(() => mockRef.get()).thenAnswer((_) async => mockSnapshot);
        when(() => mockSnapshot.exists).thenReturn(true);
        when(() => mockSnapshot.value).thenReturn({'status': 'connected'});

        final result = await roomService.joinRoom(testGuest, RoomCodes.heidelberg);

        expect(result, isNull);
      });
    });

    /// Test for the listenToRoom method.
    group('listenToRoom', () {
      test('Stream gives new RoomData if it changes', () async {
        final mockEvent = MockDatabaseEvent();
        final roomData = RoomData(host: testUser, roomCode: RoomCodes.heidelberg);

        when(() => mockRef.onValue).thenAnswer((_) => Stream.fromIterable([mockEvent]));
        when(() => mockEvent.snapshot).thenReturn(mockSnapshot);
        when(() => mockSnapshot.exists).thenReturn(true);
        when(() => mockSnapshot.value).thenReturn(roomData.toJson());

        final stream = roomService.listenToRoom(RoomCodes.heidelberg);
        final firstEmission = await stream.first;

        expect(firstEmission!.roomCode, RoomCodes.heidelberg);
      });
    });

    /// Tests for leaveRoom & deleteRoom method.
    group('leaveRoom & _deleteRoom', () {
      test('Host leaves room so the guest becomes the new host', () async {
        final roomData = RoomData(host: testUser, roomCode: RoomCodes.heidelberg);
        roomData.guest = testGuest;
        roomData.status = RoomStatus.connected;

        when(() => mockRef.get()).thenAnswer((_) async => mockSnapshot);
        when(() => mockSnapshot.exists).thenReturn(true);
        when(() => mockSnapshot.value).thenReturn(roomData.toJson());
        when(() => mockRef.update(any())).thenAnswer((_) async => {});

        await roomService.leaveRoom(RoomCodes.heidelberg, testUser);

        verify(() => mockRef.update(captureAny())).called(1);
      });

      test('Host in empty room leaves so the room gets deleted', () async {
        final roomData = RoomData(host: testUser, roomCode: RoomCodes.heidelberg);
        roomData.status = RoomStatus.waiting;

        when(() => mockRef.get()).thenAnswer((_) async => mockSnapshot);
        when(() => mockSnapshot.exists).thenReturn(true);
        when(() => mockSnapshot.value).thenReturn(roomData.toJson());
        when(() => mockRef.remove()).thenAnswer((_) async => {});

        await roomService.leaveRoom(RoomCodes.heidelberg, testUser);

        verify(() => mockRef.remove()).called(1);
      });
    });
    /// Tests for utility methods.
    group('utility methods', () {
      test('getRoom gives all correct data', () async {
        final roomData = RoomData(
          host: testUser,
          roomCode: RoomCodes.heidelberg,
        );
        roomData.status = RoomStatus.waiting;

        when(() => mockRef.get()).thenAnswer((_) async => mockSnapshot);
        when(() => mockSnapshot.exists).thenReturn(true);

        when(() => mockSnapshot.value).thenReturn(roomData.toJson());

        final room = await roomService.getRoom(RoomCodes.heidelberg);

        expect(room, isNotNull);
        expect(room!.roomCode, RoomCodes.heidelberg);
      });

      test('should correctly update "sessionId"', () async {
        when(() => mockRef.update(any())).thenAnswer((_) async => {});

        await roomService.updateSessionId(
          roomCode: RoomCodes.heidelberg,
          userId: 'user_123',
          sessionId: 'session_xyz',
          isHost: false,
        );

        verify(() => mockRef.update({'guestSessionId': 'session_xyz'})).called(1);
      });

      test('upgradeToHostDisconnect calls cancel and remove', () async {
        await roomService.upgradeToHostDisconnect(RoomCodes.heidelberg);

        verify(() => mockOnDisconnect.cancel()).called(1);
        verify(() => mockOnDisconnect.remove()).called(1);
      });

      test('cancelRoomDisconnect calls cancel', () async {
        await roomService.cancelRoomDisconnect(RoomCodes.heidelberg);
        verify(() => mockOnDisconnect.cancel()).called(1);
      });
    });
  });
}
