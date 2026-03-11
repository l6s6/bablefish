import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/session/room_service.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/room_view_model.dart';

/// Mock class for the Room Service
class MockRoomService extends Mock implements RoomService {}
/// Mock class for the Conversation Viewmodel
class MockConversationViewModel extends Mock implements ConversationViewModel {}

/// Unit test for the [RoomViewModel] class.
void main(){
  /// Test group for the Room Viewmodel
  group('room viewmodel', () {
    late RoomViewModel roomViewModel;
    late MockRoomService mockRoomService;
    late MockConversationViewModel mockConversationViewModel;
    late User testUser;
    late RoomData testRoomData;
    final fakeUser = User(userId: 'fake', username: 'fake', ltToken: '', language: Languages.english, ttsVolume: 80, allowRecording: false);
    final fakeRoom = RoomData(
        roomCode: RoomCodes.heidelberg,
        host: fakeUser,
        status: RoomStatus.waiting,
    );

    setUpAll(() {
      registerFallbackValue(fakeUser);
      registerFallbackValue(fakeRoom);
      registerFallbackValue(RoomCodes.heidelberg);
    });

    setUp(() {
      mockRoomService = MockRoomService();
      mockConversationViewModel = MockConversationViewModel();

      testUser = const User(
        userId: 'user-123',
        username: 'TestUser',
        ltToken: 'testToken',
        language: Languages.english,
        allowRecording: true,
        ttsVolume: 80,
      );

      testRoomData = RoomData(
        roomCode:   RoomCodes.heidelberg,
        host: testUser,
        status: RoomStatus.waiting,
      );

      when(() => mockConversationViewModel.isTranslationActive).thenReturn(false);
      when(() => mockConversationViewModel.clearTranscript()).thenReturn(null);

      roomViewModel = RoomViewModel(
        roomService: mockRoomService,
        conversationViewModel: mockConversationViewModel,
      );
    });
    /// Tests for the constructor and getter methods.
    group('Constructor and Getters', () {
      test('Initial values correct', () {
        expect(roomViewModel.currentUser, isNull);
        expect(roomViewModel.currentRoom, isNull);
        expect(roomViewModel.conversationViewModel, mockConversationViewModel);
        expect(roomViewModel.isLoading, false);
        expect(roomViewModel.isInRoom, false);
      });

      test('should update session ID in roomService when conversationViewModel triggers callback', () async {
        void Function(String)? capturedCallback;

        when(() => mockConversationViewModel.onSessionIdCreated = any())
            .thenAnswer((invocation) {
          capturedCallback = invocation.positionalArguments[0] as void Function(String)?;
          return null;
        });

        roomViewModel = RoomViewModel(
          roomService: mockRoomService,
          conversationViewModel: mockConversationViewModel,
        );

        when(() => mockRoomService.createRoom(any())).thenAnswer((_) async => testRoomData);
        when(() => mockRoomService.listenToRoom(any())).thenAnswer((_) => const Stream.empty());
        when(() => mockRoomService.updateSessionId(
          roomCode: any(named: 'roomCode'),
          userId: any(named: 'userId'),
          sessionId: any(named: 'sessionId'),
          isHost: any(named: 'isHost'),
        ),).thenAnswer((_) async => {});

        await roomViewModel.createRoom(testUser);

        const String newSessionId = 'session-xyz';
        expect(capturedCallback, isNotNull, reason: 'Callback not set in constructor');
        capturedCallback!(newSessionId);

        verify(() => mockRoomService.updateSessionId(
          roomCode: testRoomData.roomCode,
          userId: testUser.userId,
          sessionId: newSessionId,
          isHost: true,
        ),).called(1);
      });
    });
    /// Tests for the createRoom method.
    group('createRoom', (){
      test('should create a room and update status', () async {
        when(() => mockRoomService.createRoom(any())).thenAnswer((_) async => testRoomData);
        when(() => mockRoomService.listenToRoom(any())).thenAnswer((_) => Stream.value(testRoomData));

        final result = await roomViewModel.createRoom(testUser);

        expect(result, true);
        expect(roomViewModel.currentUser, testUser);
        expect(roomViewModel.currentRoom, testRoomData);
        expect(roomViewModel.isLoading, false);
        verify(() => mockRoomService.createRoom(testUser)).called(1);
      });
    });
    /// Tests for the joinRoom method.
    group('joinRoom', () {
      test('should join room if roomcode is valid', () async {
        final guestUser = const User(
          userId: 'user-456',
          username: 'TestUser2',
          ltToken: 'testToken2',
          language: Languages.german,
          allowRecording: true,
          ttsVolume: 80,
        );
        when(() => mockRoomService.joinRoom(any(), any())).thenAnswer((_) async => testRoomData);
        when(() => mockRoomService.listenToRoom(any())).thenAnswer((_) => Stream.value(testRoomData));

        final result = await roomViewModel.joinRoom('heidelberg', guestUser);

        expect(result, true);
        expect(roomViewModel.currentUser, guestUser);
        verify(() => mockRoomService.joinRoom(guestUser, RoomCodes.heidelberg)).called(1);
      });
      
      test('should be false with  invalid roomcode', () async {
        final result = await roomViewModel.joinRoom('karlsruhe', testUser);

        expect(result, false);
        expect(roomViewModel.currentRoom, isNull);
      });
    });
    /// Tests for the leaveRoom method.
    group('leaveRoom', () {
      test('should leave Room', () async {
        when(() => mockRoomService.createRoom(any())).thenAnswer((_) async => testRoomData);
        when(() => mockRoomService.listenToRoom(any())).thenAnswer((_) => const Stream.empty());
        when(() => mockRoomService.leaveRoom(any(), any())).thenAnswer((_) async => {});
        when(() => mockConversationViewModel.stopConversation()).thenAnswer((_) async => {});

        await roomViewModel.createRoom(testUser);
        await roomViewModel.leaveRoom(testUser);

        expect(roomViewModel.currentRoom, isNull);
        expect(roomViewModel.currentUser, isNull);
        expect(roomViewModel.isInRoom, false);
        verify(() => mockRoomService.leaveRoom(testRoomData.roomCode, testUser)).called(1);
        verify(() => mockConversationViewModel.clearTranscript()).called(1);
      });
    });
    /// Tests for the listening logic.
    group('Stream Listening & Conversation Logic', () {
      test('should start conversation when status switches to connected', () async {
        final guestUser = const User(
          userId: 'user-456',
          username: 'TestUser2',
          ltToken: 'testToken2',
          language: Languages.german,
          allowRecording: true,
          ttsVolume: 80,
        );
        final controller = StreamController<RoomData?>();

        when(() => mockRoomService.listenToRoom(any())).thenAnswer((_) => controller.stream);
        when(() => mockRoomService.createRoom(any())).thenAnswer((_) async => testRoomData);
        when(() => mockConversationViewModel.startConversation(
          currentUser: any(named: 'currentUser'),
          roomData: any(named: 'roomData'),
          isHost: any(named: 'isHost'),
          partnerName: any(named: 'partnerName'),
        ),).thenAnswer((_) async => 'session-id');
        when(() => mockConversationViewModel.mySessionId).thenReturn('my-session-id');

        await roomViewModel.createRoom(testUser);

        final connectedRoom = RoomData(
          roomCode: RoomCodes.heidelberg,
          host: testUser,
          guest: guestUser,
          status: RoomStatus.connected,
        );
        controller.add(connectedRoom);

        await Future.delayed(Duration.zero);

        verify(() => mockConversationViewModel.startConversation(
          currentUser: testUser,
          roomData: connectedRoom,
          isHost: true,
          partnerName: 'TestUser2',
        ),).called(1);

        await controller.close();
      });

      test('should stop conversation and clear transcript when partner leaves (connected -> waiting)', () async {
        final controller = StreamController<RoomData?>();

        when(() => mockRoomService.listenToRoom(any())).thenAnswer((_) => controller.stream);
        when(() => mockRoomService.createRoom(any())).thenAnswer((_) async => testRoomData);

        when(() => mockConversationViewModel.startConversation(
          currentUser: any(named: 'currentUser'),
          roomData: any(named: 'roomData'),
          isHost: any(named: 'isHost'),
          partnerName: any(named: 'partnerName'),
        ),).thenAnswer((_) async => 'fake-session-id');

        when(() => mockConversationViewModel.isTranslationActive).thenReturn(true);
        when(() => mockConversationViewModel.stopConversation()).thenAnswer((_) async => {});
        when(() => mockConversationViewModel.mySessionId).thenReturn('my-id');

        await roomViewModel.createRoom(testUser);

        final connectedRoom = RoomData(
          roomCode: RoomCodes.heidelberg,
          host: testUser,
          guest: const User(
              userId: 'guest',
              username: 'Guest',
              ltToken: '',
              language: Languages.german,
              ttsVolume: 80,
              allowRecording: false,
          ),
          status: RoomStatus.connected,
        );

        controller.add(connectedRoom);

        await Future.delayed(Duration.zero);

        final waitingRoom = RoomData(
          roomCode: RoomCodes.heidelberg,
          host: testUser,
          status: RoomStatus.waiting,
        );

        controller.add(waitingRoom);
        await Future.delayed(Duration.zero);

        verify(() => mockConversationViewModel.stopConversation()).called(1);
        verify(() => mockConversationViewModel.clearTranscript()).called(1);
        expect(roomViewModel.currentRoom!.status, RoomStatus.waiting);

        await controller.close();
      });
    });
    /// Test for Error handling.
    group('Error Handling', () {
      test('should set isLoading to false when not able to joinRoom', () async {
        when(() => mockRoomService.joinRoom(any(), any())).thenThrow(Exception('Network Error'));
        try {
          await roomViewModel.joinRoom('heidelberg', testUser);
        } catch (_) {}

        expect(roomViewModel.isLoading, false);
      });
    });

    /// Test for the dispose method.
    group('Dispose', () {
      test('should cancel room subscription when disposed', () async {
        final controller = StreamController<RoomData?>();
        when(() => mockRoomService.listenToRoom(any())).thenAnswer((_) => controller.stream);
        when(() => mockRoomService.createRoom(any())).thenAnswer((_) async => testRoomData);

        await roomViewModel.createRoom(testUser);

        roomViewModel.dispose();

        final connectedRoom = RoomData(
          roomCode: testRoomData.roomCode,
          host: testUser,
          status: RoomStatus.connected,
        );
        controller.add(connectedRoom);

        await Future.delayed(Duration.zero);

        expect(roomViewModel.currentRoom!.status, RoomStatus.waiting);

        await controller.close();
      });
    });
  });
}
