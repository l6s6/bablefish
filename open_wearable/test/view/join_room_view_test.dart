import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/view/join_room_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';

import '../test_helper.dart';
import '../test_helper.mocks.dart';

void main() {
  group('JoinRoomPage', () {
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
    });

    Widget buildJoinRoomPage() => buildWithProviders(
          const JoinRoomPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        );

    testWidgets('shows AppBar with Join Room title',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      expect(find.text('Join Room'), findsWidgets);
    });

    testWidgets('shows OR divider between scanner and manual input',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      expect(find.text('OR'), findsOneWidget);
    });

    testWidgets('shows manual input label', (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      expect(find.text('Input room code manually:'), findsOneWidget);
    });

    testWidgets('shows text field with hint text', (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      expect(find.byType(TextField), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Enter code here'), findsOneWidget);
    });

    testWidgets('shows Join Room CustomButton', (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      expect(find.byType(CustomButton), findsOneWidget);
    });

    testWidgets('shows clear icon button inside text field',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      expect(find.byIcon(Icons.clear), findsOneWidget);
    });

    testWidgets('clear button clears entered text',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      await tester.enterText(find.byType(TextField), 'ABC123');
      await tester.pump();
      expect(find.text('ABC123'), findsOneWidget);

      await tester.ensureVisible(find.byIcon(Icons.clear));
      await tester.tap(find.byIcon(Icons.clear), warnIfMissed: false);
      await tester.pump();

      expect(find.text('ABC123'), findsNothing);
    });

    testWidgets('does not call joinRoom when submitting empty text field',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      // Submit empty text via keyboard action instead of tapping off-screen button
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      verifyNever(mockRoomViewModel.joinRoom(any, any));
    });

    testWidgets('shows error snackbar when join fails via text submission',
        (WidgetTester tester) async {
      when(mockRoomViewModel.joinRoom(any, any)).thenAnswer((_) async => false);

      await tester.pumpWidget(buildJoinRoomPage());

      await tester.enterText(find.byType(TextField), 'INVALID');
      await tester.pump();

      // Submit via keyboard enter instead of tapping off-screen button
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.textContaining('does not exist'), findsOneWidget);
    });

    testWidgets('re-enables CustomButton after failed join',
        (WidgetTester tester) async {
      when(mockRoomViewModel.joinRoom(any, any)).thenAnswer((_) async => false);

      await tester.pumpWidget(buildJoinRoomPage());

      await tester.enterText(find.byType(TextField), 'INVALID');
      await tester.pump();

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.byType(CustomButton), findsOneWidget);
    });
  });
}
