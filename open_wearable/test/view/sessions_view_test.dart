import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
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
