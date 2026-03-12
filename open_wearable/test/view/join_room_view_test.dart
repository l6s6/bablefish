import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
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

    testWidgets('shows loading indicator during join attempt',
        (WidgetTester tester) async {
      // Make joinRoom never complete to keep loading state
      final completer = Completer<bool>();
      when(mockRoomViewModel.joinRoom(any, any))
          .thenAnswer((_) => completer.future);

      await tester.pumpWidget(buildJoinRoomPage());

      await tester.enterText(find.byType(TextField), 'BERLIN');
      await tester.pump();

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      // During loading, CircularProgressIndicator replaces the button
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Cleanup: complete the future
      completer.complete(false);
      await tester.pumpAndSettle();
    });

    testWidgets('changes screen on join', (WidgetTester tester) async {
      when(mockRoomViewModel.joinRoom(any, any)).thenAnswer((_) async => true);
      when(mockConversationViewModel.transcript).thenReturn([]);
      when(mockConversationViewModel.hasTranslationError).thenReturn(false);
      when(mockConversationViewModel.isTranslationActive).thenReturn(false);
      when(mockConversationViewModel.isPartnerSpeaking).thenReturn(false);
      when(mockGestureViewModel.setupGestureCallbacks(
        onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
        onLeaveRoom: anyNamed('onLeaveRoom'),
        isInRoom: anyNamed('isInRoom'),
      )).thenReturn(null);
      when(mockRoomViewModel.currentRoom).thenReturn(null);

      await tester.pumpWidget(buildJoinRoomPage());
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'BERLIN');
      await tester.pump();

      await tester.scrollUntilVisible(
        find.byType(CustomButton),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();

      await tester.tap(find.byType(CustomButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Conversation'), findsOneWidget);
    });

    testWidgets('QR scanner container is present', (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      // MobileScanner widget should be in the tree
      expect(find.byType(MobileScanner), findsOneWidget);
    });

    testWidgets('OR divider text is bold', (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      final orText = tester.widget<Text>(find.text('OR'));
      expect(orText.style?.fontWeight, FontWeight.bold);
    });

    testWidgets('manual label text is bold', (WidgetTester tester) async {
      await tester.pumpWidget(buildJoinRoomPage());

      final labelText =
          tester.widget<Text>(find.text('Input room code manually:'));
      expect(labelText.style?.fontWeight, FontWeight.bold);
    });

    testWidgets('calls joinRoom with trimmed text input',
        (WidgetTester tester) async {
      when(mockRoomViewModel.joinRoom(any, any)).thenAnswer((_) async => false);

      await tester.pumpWidget(buildJoinRoomPage());

      await tester.enterText(find.byType(TextField), '  berlin  ');
      await tester.pump();

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      verify(mockRoomViewModel.joinRoom('berlin', any)).called(1);
    });
  });
}
