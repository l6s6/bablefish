import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/sessions_view.dart';

import '../test/test_helper.dart';
import '../test/test_helper.mocks.dart';

void main() {
  group('Pflichtenheft Scenarios', () {
    late MockRoomViewModel mockRoomViewModel;
    late MockSettingsViewModel mockSettingsViewModel;
    late MockConversationViewModel mockConversationViewModel;
    late MockGestureViewModel mockGestureViewModel;
    late MockVoiceCommandViewModel mockVoiceCommandViewModel;

    const testUser = User(
      userId: 'user-1',
      username: 'TestUser',
      language: Languages.english,
      ltToken: 'token-123',
      allowRecording: true,
      ttsVolume: 80,
    );

    setUp(() {
      mockRoomViewModel = MockRoomViewModel();
      mockSettingsViewModel = MockSettingsViewModel();
      mockConversationViewModel = MockConversationViewModel();
      mockGestureViewModel = MockGestureViewModel();
      mockVoiceCommandViewModel = MockVoiceCommandViewModel();

      when(mockSettingsViewModel.user).thenReturn(testUser);
      when(mockRoomViewModel.isLoading).thenReturn(false);
      when(mockRoomViewModel.currentRoom).thenReturn(null);
      when(mockConversationViewModel.transcript).thenReturn([]);
      when(mockConversationViewModel.hasTranslationError).thenReturn(false);
      when(mockConversationViewModel.isTranslationActive).thenReturn(false);
      when(mockConversationViewModel.isRecording).thenReturn(false);
      when(mockConversationViewModel.isMuted).thenReturn(false);
      when(mockConversationViewModel.isPartnerSpeaking).thenReturn(false);
      when(mockConversationViewModel.translationStatus)
          .thenReturn(TranslatorStatus.ready);
    });

    Widget buildSessionsPage() => buildWithProviders(
          const SessionsPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        );

    testWidgets('T1 & T2: Create, share and leave session', (tester) async {
      final waitingRoom = RoomData(
        roomCode: RoomCodes.berlin,
        host: testUser,
        status: RoomStatus.waiting,
      );

      when(mockRoomViewModel.createRoom(any)).thenAnswer((_) async {
        // Simulate room creation: update currentRoom mock
        when(mockRoomViewModel.currentRoom).thenReturn(waitingRoom);
        return true;
      });

      // Step 1: Render SessionsPage (landing page)
      await tester.pumpWidget(buildSessionsPage());
      await tester.pump();

      // Verify SessionsPage is showing
      expect(find.text('Create Room'), findsOneWidget);
      expect(find.text('Join Room'), findsOneWidget);

      // Step 2: Tap Create Room
      await tester.tap(find.text('Create Room'));
      await tester.pumpAndSettle();

      // Verify createRoom was called
      verify(mockRoomViewModel.createRoom(any)).called(1);

      // After successful creation, we navigate to ConversationPage
      // which shows ShareRoomPage (waiting state)
      expect(find.text('Conversation'), findsOneWidget);
      expect(find.text('Waiting for partner...'), findsOneWidget);
      // Check if room was shared successfully
      expect(find.text('BERLIN'), findsOneWidget);

      // Step 3: Leave the room via call_end button
      await tester.tap(find.byIcon(Icons.call_end));
      await tester.pumpAndSettle();

      // Confirmation dialog should appear
      expect(find.text('Leave Room?'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget);

      // Step 4: Confirm leaving
      when(mockRoomViewModel.leaveRoom(any)).thenAnswer((_) async {});

      await tester.tap(find.text('Confirm'));
      // Use limited pumps instead of pumpAndSettle because the navigation
      // to BablefishApp triggers async initialization without required providers
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify leaveRoom was called
      verify(mockRoomViewModel.leaveRoom(any)).called(1);
    });

    testWidgets('T3: Join room via manual code and leave session',
        (tester) async {
      const hostUser = User(
        userId: 'host-1',
        username: 'HostUser',
        language: Languages.german,
        ltToken: 'host-token',
        allowRecording: true,
        ttsVolume: 80,
      );

      final connectedRoom = RoomData(
        roomCode: RoomCodes.paris,
        host: hostUser,
        guest: testUser,
        status: RoomStatus.connected,
      );

      when(mockRoomViewModel.joinRoom(any, any)).thenAnswer((_) async {
        when(mockRoomViewModel.currentRoom).thenReturn(connectedRoom);
        return true;
      });

      await tester.pumpWidget(buildSessionsPage());
      await tester.pump();

      // Verify SessionsPage is showing
      expect(find.text('Create Room'), findsOneWidget);
      expect(find.text('Join Room'), findsOneWidget);

      // Tap Join Room to navigate to JoinRoomPage
      await tester.tap(find.text('Join Room'));
      await tester.pumpAndSettle();

      // Verify JoinRoomPage is visible
      expect(find.text('Input room code manually:'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Enter room code manually
      await tester.enterText(find.byType(TextField), 'paris');
      await tester.pump();

      // Submit via keyboard enter
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // Verify joinRoom was called with the correct code
      verify(mockRoomViewModel.joinRoom('paris', any)).called(1);

      // After successful join, we should be on ConversationPage
      expect(find.text('Conversation'), findsOneWidget);
      // Partner info should be visible (host's username since testUser is guest)
      expect(find.textContaining('HostUser'), findsOneWidget);

      // Step 5: Leave the room
      await tester.tap(find.byIcon(Icons.call_end));
      await tester.pumpAndSettle();

      // Confirmation dialog
      expect(find.text('Leave Room?'), findsOneWidget);

      when(mockRoomViewModel.leaveRoom(any)).thenAnswer((_) async {});

      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      verify(mockRoomViewModel.leaveRoom(any)).called(1);
    });

    testWidgets('T4: Cannot join a room that is already full', (tester) async {
      // Simulate a full room: joinRoom returns false (room status is "connected")
      when(mockRoomViewModel.joinRoom(any, any)).thenAnswer((_) async => false);

      await tester.pumpWidget(buildSessionsPage());
      await tester.pump();

      // Navigate to JoinRoomPage
      await tester.tap(find.text('Join Room'));
      await tester.pumpAndSettle();

      // Verify JoinRoomPage is visible
      expect(find.text('Input room code manually:'), findsOneWidget);

      // Enter room code of a full room
      await tester.enterText(find.byType(TextField), 'paris');
      await tester.pump();

      //  Submit via keyboard enter
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // Verify joinRoom was called
      verify(mockRoomViewModel.joinRoom('paris', any)).called(1);

      // Should NOT navigate to ConversationPage
      expect(find.text('Conversation'), findsNothing);

      // Should still be on JoinRoomPage
      expect(find.text('Input room code manually:'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Error snackbar should be visible
      expect(find.textContaining('is already full'), findsOneWidget);
    });
  });
}
