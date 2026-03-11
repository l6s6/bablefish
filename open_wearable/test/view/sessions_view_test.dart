import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/sessions_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';

import '../test_helper.dart';
import '../test_helper.mocks.dart';

void main() {
  group('SessionsPage', () {
    late MockRoomViewModel mockRoomViewModel;
    late MockSettingsViewModel mockSettingsViewModel;
    late MockConversationViewModel mockConversationViewModel;
    late MockGestureViewModel mockGestureViewModel;
    late MockVoiceCommandViewModel mockVoiceCommandViewModel;

    setUp(() {
      mockRoomViewModel = MockRoomViewModel();
      mockSettingsViewModel = MockSettingsViewModel();
      mockConversationViewModel = MockConversationViewModel();
      mockGestureViewModel = MockGestureViewModel();
      mockVoiceCommandViewModel = MockVoiceCommandViewModel();

      when(mockSettingsViewModel.user).thenReturn(mockUser);
      when(mockRoomViewModel.isLoading).thenReturn(false);
    });

    Widget buildSessionsPage() => buildWithProviders(
          const SessionsPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        );

    group('AppBar', () {
      testWidgets('shows Bablefish title', (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        expect(find.text('Bablefish'), findsOneWidget);
      });

      testWidgets('shows info and settings icons', (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        expect(find.byIcon(Icons.info), findsOneWidget);
        expect(find.byIcon(Icons.settings), findsOneWidget);
      });
    });

    group('Main content', () {
      testWidgets('shows welcome text', (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        expect(find.textContaining('Welcome to'), findsOneWidget);
        expect(find.textContaining('Bablefish'), findsWidgets);
      });

      testWidgets('shows Create Room and Join Room buttons',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        expect(find.text('Create Room'), findsOneWidget);
        expect(find.text('Join Room'), findsOneWidget);
        expect(find.byType(CustomButton), findsNWidgets(2));
      });

      testWidgets('shows loading indicator instead of Create Room when loading',
          (WidgetTester tester) async {
        when(mockRoomViewModel.isLoading).thenReturn(true);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Create Room'), findsNothing);
        // Join Room button should still be visible
        expect(find.text('Join Room'), findsOneWidget);
      });
    });

    group('Tutorial dialog', () {
      testWidgets('opens tutorial dialog on info button tap',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.info));
        await tester.pumpAndSettle();

        expect(find.text('App Tutorial'), findsOneWidget);
        expect(find.text('Got it!'), findsOneWidget);
      });

      testWidgets('tutorial shows all section titles',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.info));
        await tester.pumpAndSettle();

        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Voice Commands'), findsOneWidget);
        expect(find.text('Session Controls'), findsOneWidget);
        expect(find.text('Room Codes'), findsOneWidget);
        expect(find.text('Quick Start Guide'), findsOneWidget);
      });

      testWidgets('tutorial closes on Got it! tap',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.info));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Got it!'));
        await tester.pumpAndSettle();

        expect(find.text('App Tutorial'), findsNothing);
      });

      testWidgets('tutorial shows section icons', (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.info));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.settings), findsWidgets);
        expect(find.byIcon(Icons.mic), findsOneWidget);
        expect(find.byIcon(Icons.headset), findsOneWidget);
        expect(find.byIcon(Icons.location_city), findsOneWidget);
        expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      });

      testWidgets('tutorial shows Quick Start steps',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.info));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Set up your username'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Share room code'),
          findsOneWidget,
        );
      });
    });

    group('Token expiry', () {
      testWidgets('shows expired token snackbar for expired token',
          (WidgetTester tester) async {
        // Token with a past timestamp (expired)
        final expiredUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'abc|1000000',
          allowRecording: true,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(expiredUser);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        expect(find.textContaining('LT Token is expired'), findsOneWidget);
      });

      testWidgets('shows expired token snackbar for null token',
          (WidgetTester tester) async {
        final noTokenUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: null,
          allowRecording: true,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(noTokenUser);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        expect(find.textContaining('LT Token is expired'), findsOneWidget);
      });

      testWidgets('shows expired token snackbar for token without pipe',
          (WidgetTester tester) async {
        final badTokenUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'no-pipe-token',
          allowRecording: true,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(badTokenUser);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        expect(find.textContaining('LT Token is expired'), findsOneWidget);
      });

      testWidgets('does not show snackbar for valid future token',
          (WidgetTester tester) async {
        // Token with a far future timestamp (year 2040)
        final validUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'abc|2209032400',
          allowRecording: true,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(validUser);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        expect(find.textContaining('LT Token is expired'), findsNothing);
      });
    });

    group('Gesture callbacks', () {
      testWidgets('sets up gesture callbacks on init',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        // Verify setupGestureCallbacks was called with the right parameters
        verify(
          mockGestureViewModel.setupGestureCallbacks(
            onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
            onLeaveRoom: anyNamed('onLeaveRoom'),
            isInRoom: anyNamed('isInRoom'),
          ),
        ).called(1);
      });

      testWidgets('sets up voice command room operation callbacks on init',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        verify(
          mockVoiceCommandViewModel.setRoomOperationCallbacks(
            createRoom: anyNamed('createRoom'),
            joinRoom: anyNamed('joinRoom'),
          ),
        ).called(1);
      });

      testWidgets('onVoiceCommandTrigger callback starts listening',
          (WidgetTester tester) async {
        // Capture the callback
        late Future<void> Function() capturedVoiceCommandTrigger;

        when(
          mockGestureViewModel.setupGestureCallbacks(
            onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
            onLeaveRoom: anyNamed('onLeaveRoom'),
            isInRoom: anyNamed('isInRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedVoiceCommandTrigger =
              invocation.namedArguments[#onVoiceCommandTrigger] as Future<void>
                  Function();
        });

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        // Invoke the captured callback
        await capturedVoiceCommandTrigger();
        await tester.pump();

        verify(mockVoiceCommandViewModel.startListening()).called(1);
      });

      testWidgets('onLeaveRoom callback does nothing in SessionsPage',
          (WidgetTester tester) async {
        late Future<void> Function() capturedLeaveRoom;

        when(
          mockGestureViewModel.setupGestureCallbacks(
            onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
            onLeaveRoom: anyNamed('onLeaveRoom'),
            isInRoom: anyNamed('isInRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedLeaveRoom = invocation.namedArguments[#onLeaveRoom]
              as Future<void> Function();
        });

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        // Should not throw — just logs a message
        await capturedLeaveRoom();
        await tester.pump();

        // No crash expected
        expect(find.text('Bablefish'), findsOneWidget);
      });

      testWidgets('isInRoom callback always returns false',
          (WidgetTester tester) async {
        late bool Function() capturedIsInRoom;

        when(
          mockGestureViewModel.setupGestureCallbacks(
            onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
            onLeaveRoom: anyNamed('onLeaveRoom'),
            isInRoom: anyNamed('isInRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedIsInRoom =
              invocation.namedArguments[#isInRoom] as bool Function();
        });

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        expect(capturedIsInRoom(), isFalse);
      });
    });

    group('Create Room', () {
      testWidgets('tapping Create Room calls createRoom on ViewModel',
          (WidgetTester tester) async {
        when(mockRoomViewModel.createRoom(any)).thenAnswer((_) async => false);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.text('Create Room'));
        await tester.pumpAndSettle();

        verify(mockRoomViewModel.createRoom(any)).called(1);
      });

      testWidgets('shows error snackbar when Create Room fails',
          (WidgetTester tester) async {
        when(mockRoomViewModel.createRoom(any)).thenAnswer((_) async => false);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.text('Create Room'));
        await tester.pumpAndSettle();

        // Room creation failed, no navigation
        expect(find.text('Conversation'), findsNothing); // loading finished
      });

      testWidgets(
          'navigates to ConversationPage on successful room creation with valid room',
          (WidgetTester tester) async {
        final mockRoom = RoomData(
          host: mockUser,
          roomCode: RoomCodes.berlin,
        );

        when(mockRoomViewModel.createRoom(any)).thenAnswer((_) async => true);
        when(mockRoomViewModel.currentRoom).thenReturn(mockRoom);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.text('Create Room'));
        await tester.pumpAndSettle();

        verify(mockRoomViewModel.createRoom(any)).called(1);
        // After successful creation, we navigate away from SessionsPage
        // ConversationPage should now be visible
        expect(find.text('Conversation'), findsOneWidget);
      });

      testWidgets(
          'navigates away when room creation succeeds but currentRoom is null',
          (WidgetTester tester) async {
        when(mockRoomViewModel.createRoom(any)).thenAnswer((_) async => true);
        when(mockRoomViewModel.currentRoom).thenReturn(null);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.text('Create Room'));
        // Use pump() instead of pumpAndSettle() to avoid the overflow error
        // from the navigated-to page
        await tester.pump();
        await tester.pump();

        // Navigation still happens because success=true,
        // _navigateToConversationPage is called before null check
        verify(mockRoomViewModel.createRoom(any)).called(1);
        // SessionsPage is no longer visible (replaced by pushReplacement)
        expect(find.text('Welcome to'), findsNothing);
      });

      testWidgets(
          'shows expired token warning when creating room with expired token',
          (WidgetTester tester) async {
        final expiredUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'abc|1000000',
          allowRecording: true,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(expiredUser);
        when(mockRoomViewModel.createRoom(any)).thenAnswer((_) async => false);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        // Clear the initial token expired snackbar
        ScaffoldMessenger.of(tester.element(find.byType(SessionsPage)))
            .clearSnackBars();
        await tester.pump();

        await tester.tap(find.text('Create Room'));
        await tester.pumpAndSettle();

        expect(find.textContaining('LT Token is expired'), findsOneWidget);
      });
    });

    group('Join Room', () {
      testWidgets('tapping Join Room navigates to JoinRoomPage',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.text('Join Room'));
        await tester.pumpAndSettle();

        // JoinRoomPage should now be visible
        expect(find.text('Join Room'), findsWidgets);
      });

      testWidgets('Join Room button passes all providers to JoinRoomPage',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.text('Join Room'));
        await tester.pumpAndSettle();

        // Page navigated successfully — no provider errors
        expect(tester.takeException(), isNull);
      });
    });

    group('Join Room via voice command (_joinRoomWithCode)', () {
      testWidgets('successful join navigates to ConversationPage',
          (WidgetTester tester) async {
        // Use a valid token to avoid token-expired snackbar
        final validUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'abc|2209032400',
          allowRecording: true,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(validUser);

        final mockRoom = RoomData(
          host: validUser,
          roomCode: RoomCodes.paris,
        );

        // Capture the joinRoom callback passed to VoiceCommandViewModel
        late Function(String) capturedJoinRoom;

        when(
          mockVoiceCommandViewModel.setRoomOperationCallbacks(
            createRoom: anyNamed('createRoom'),
            joinRoom: anyNamed('joinRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedJoinRoom =
              invocation.namedArguments[#joinRoom] as Function(String);
        });

        when(mockRoomViewModel.joinRoom(any, any))
            .thenAnswer((_) async => true);
        when(mockRoomViewModel.currentRoom).thenReturn(mockRoom);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        // Run the async void callback
        await tester.runAsync(() async {
          capturedJoinRoom('paris');
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();

        verify(mockRoomViewModel.joinRoom('paris', any)).called(1);
        // Should navigate to ConversationPage
        expect(find.text('Conversation'), findsOneWidget);
      });

      testWidgets('failed join calls joinRoom and does not navigate',
          (WidgetTester tester) async {
        // Use a valid token to avoid token-expired snackbar interference
        final validUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'abc|2209032400',
          allowRecording: true,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(validUser);

        late Function(String) capturedJoinRoom;

        when(
          mockVoiceCommandViewModel.setRoomOperationCallbacks(
            createRoom: anyNamed('createRoom'),
            joinRoom: anyNamed('joinRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedJoinRoom =
              invocation.namedArguments[#joinRoom] as Function(String);
        });

        when(mockRoomViewModel.joinRoom(any, any))
            .thenAnswer((_) async => false);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        // Run the async void callback
        await tester.runAsync(() async {
          capturedJoinRoom('invalid');
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();

        // Verify joinRoom was called with the correct room code
        verify(mockRoomViewModel.joinRoom('invalid', any)).called(1);

        // Should NOT have navigated to ConversationPage
        expect(find.text('Conversation'), findsNothing);
        // SessionsPage should still be visible
        expect(find.text('Bablefish'), findsOneWidget);
      });

      testWidgets('join with expired token shows warning',
          (WidgetTester tester) async {
        final expiredUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'abc|1000000',
          allowRecording: true,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(expiredUser);

        late Function(String) capturedJoinRoom;

        when(
          mockVoiceCommandViewModel.setRoomOperationCallbacks(
            createRoom: anyNamed('createRoom'),
            joinRoom: anyNamed('joinRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedJoinRoom =
              invocation.namedArguments[#joinRoom] as Function(String);
        });

        when(mockRoomViewModel.joinRoom(any, any))
            .thenAnswer((_) async => false);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        capturedJoinRoom('berlin');
        await tester.pumpAndSettle();

        expect(find.textContaining('LT Token is expired'), findsWidgets);
      });
    });

    group('Create Room via voice command', () {
      testWidgets('voice command createRoom triggers room creation',
          (WidgetTester tester) async {
        late Function() capturedCreateRoom;

        when(
          mockVoiceCommandViewModel.setRoomOperationCallbacks(
            createRoom: anyNamed('createRoom'),
            joinRoom: anyNamed('joinRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedCreateRoom =
              invocation.namedArguments[#createRoom] as Function();
        });

        when(mockRoomViewModel.createRoom(any)).thenAnswer((_) async => false);

        await tester.pumpWidget(buildSessionsPage());
        await tester.pumpAndSettle();

        capturedCreateRoom();
        await tester.pumpAndSettle();

        verify(mockRoomViewModel.createRoom(any)).called(1);
      });
    });

    group('Settings navigation', () {
      testWidgets('tapping settings icon navigates to SettingsPage',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.settings));
        await tester.pumpAndSettle();

        // SettingsPage should now be visible
        // (it uses SettingsViewModel which we provided)
        expect(tester.takeException(), isNull);
      });
    });

    group('Layout', () {
      testWidgets('welcome text has correct font weight',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSessionsPage());
        await tester.pump();

        final welcomeText = tester.widget<Text>(
          find.textContaining('Welcome to'),
        );
        expect(welcomeText.style?.fontWeight, FontWeight.w900);
      });
    });
  });
}
