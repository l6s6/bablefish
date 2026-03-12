import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/view/bablefish_view.dart';

import '../test_helper.dart';
import '../test_helper.mocks.dart';

void main() {
  group('BablefishView', () {
    late MockSettingsViewModel mockSettingsViewModel;
    late MockRoomViewModel mockRoomViewModel;
    late MockRecordingViewModel mockRecordingViewModel;
    late MockConversationViewModel mockConversationViewModel;
    late MockGestureViewModel mockGestureViewModel;
    late MockVoiceCommandViewModel mockVoiceCommandViewModel;

    setUp(() {
      mockSettingsViewModel = MockSettingsViewModel();
      mockRoomViewModel = MockRoomViewModel();
      mockRecordingViewModel = MockRecordingViewModel();
      mockConversationViewModel = MockConversationViewModel();
      mockGestureViewModel = MockGestureViewModel();
      mockVoiceCommandViewModel = MockVoiceCommandViewModel();

      when(mockSettingsViewModel.user).thenReturn(mockUser);
      when(mockRoomViewModel.currentRoom).thenReturn(null);
      when(mockRoomViewModel.isLoading).thenReturn(false);
      when(mockRecordingViewModel.recordings).thenReturn([]);
      when(mockConversationViewModel.transcript).thenReturn([]);
      when(mockConversationViewModel.hasTranslationError).thenReturn(false);
      when(mockConversationViewModel.isTranslationActive).thenReturn(false);
      when(mockConversationViewModel.isPartnerSpeaking).thenReturn(false);
    });

    Widget buildBablefishView() => buildWithProviders(
          const BablefishView(),
          settingsViewModel: mockSettingsViewModel,
          roomViewModel: mockRoomViewModel,
          recordingViewModel: mockRecordingViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        );

    testWidgets('renders bottom navigation with two tab labels',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildBablefishView());
      await tester.pumpAndSettle();

      expect(find.text('Sessions'), findsOneWidget);
      expect(find.text('Recordings'), findsOneWidget);
    });

    testWidgets('Sessions tab has people icon', (WidgetTester tester) async {
      await tester.pumpWidget(buildBablefishView());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.people), findsOneWidget);
    });

    testWidgets('Recordings tab has chat_bubble_outline icon',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildBablefishView());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    });

    testWidgets('shows Sessions page by default', (WidgetTester tester) async {
      await tester.pumpWidget(buildBablefishView());
      await tester.pumpAndSettle();

      expect(find.text('Bablefish'), findsOneWidget);
    });

    testWidgets('switches to Recordings page when tapping Recordings tab',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildBablefishView());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Recordings'));
      await tester.pumpAndSettle();

      expect(find.text('Recordings'), findsNWidgets(2));
    });

    testWidgets('switches back to Sessions page when tapping Sessions tab',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildBablefishView());
      await tester.pumpAndSettle();

      // Go to Recordings
      await tester.tap(find.text('Recordings'));
      await tester.pumpAndSettle();

      // Go back to Sessions
      await tester.tap(find.text('Sessions'));
      await tester.pumpAndSettle();

      expect(find.text('Bablefish'), findsOneWidget);
    });

    group('Gesture Lifecycle Management', () {
      testWidgets('enables gestures when view is initialized',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        verify(mockGestureViewModel.setEnabled(true)).called(1);
      });

      testWidgets('enables gestures via post-frame callback',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        verify(mockGestureViewModel.setEnabled(true)).called(1);

        clearInteractions(mockGestureViewModel);

        // Pump more frames
        await tester.pump();
        await tester.pump();

        verifyNever(mockGestureViewModel.setEnabled(any));
      });

      testWidgets('disables gestures when back button is pressed',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        // Find the PopScope widget
        final popScope = tester.widget<PopScope>(find.byType(PopScope));

        // Clear any previous interactions
        clearInteractions(mockGestureViewModel);

        // Manually invoke the callback as if back was pressed
        popScope.onPopInvokedWithResult!(true, null);

        // Verify setEnabled(false) was called to disable gestures
        verify(mockGestureViewModel.setEnabled(false)).called(1);
      });

      testWidgets('does not disable gestures if pop was cancelled',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        // Find the PopScope widget
        final popScope = tester.widget<PopScope>(find.byType(PopScope));

        // Clear any previous interactions
        clearInteractions(mockGestureViewModel);

        // Manually invoke the callback with didPop=false (cancelled)
        popScope.onPopInvokedWithResult!(false, null);

        // Verify setEnabled was NOT called
        verifyNever(mockGestureViewModel.setEnabled(false));
      });

      testWidgets('enables gestures only once on initialization',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        verify(mockGestureViewModel.setEnabled(true)).called(1);

        clearInteractions(mockGestureViewModel);

        // Pump again to ensure it's not called multiple times
        await tester.pump();
        await tester.pump();

        verifyNever(mockGestureViewModel.setEnabled(any));
      });

      testWidgets('switching tabs does not affect gesture state',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        clearInteractions(mockGestureViewModel);

        await tester.tap(find.text('Recordings'));
        await tester.pumpAndSettle();

        verifyNever(mockGestureViewModel.setEnabled(any));

        await tester.tap(find.text('Sessions'));
        await tester.pumpAndSettle();

        verifyNever(mockGestureViewModel.setEnabled(any));
      });

      testWidgets('re-enables gestures when view is recreated',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        verify(mockGestureViewModel.setEnabled(true)).called(1);

        await tester.pumpWidget(Container());
        await tester.pumpAndSettle();

        clearInteractions(mockGestureViewModel);

        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        verify(mockGestureViewModel.setEnabled(true)).called(1);
      });

      testWidgets('PopScope is configured with canPop true',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        final popScope = tester.widget<PopScope>(find.byType(PopScope));

        expect(popScope.canPop, true);

        expect(popScope.onPopInvokedWithResult, isNotNull);
      });
    });
  });
}
