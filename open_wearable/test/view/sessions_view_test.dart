import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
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
    });
  });
}
