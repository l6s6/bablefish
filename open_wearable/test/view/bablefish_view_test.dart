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

      // SessionsPage shows the "Bablefish" AppBar title
      expect(find.text('Bablefish'), findsOneWidget);
    });

    testWidgets('switches to Recordings page when tapping Recordings tab',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildBablefishView());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Recordings'));
      await tester.pumpAndSettle();

      // RecordingsListPage shows the "Recordings" AppBar title
      // The bottom nav label "Recordings" is also present, so we expect two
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

        // Verify setEnabled(true) was called to enable gestures
        verify(mockGestureViewModel.setEnabled(true)).called(1);
      });

      testWidgets('enables gestures via post-frame callback',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        // Verify setEnabled was called (from post-frame callback in BablefishView.initState)
        verify(mockGestureViewModel.setEnabled(true)).called(1);

        // Clear interactions to verify no additional calls happen
        clearInteractions(mockGestureViewModel);

        // Pump more frames
        await tester.pump();
        await tester.pump();

        // Verify no additional setEnabled calls were made (only called once via post-frame callback)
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

        // Verify setEnabled(true) was called exactly once
        verify(mockGestureViewModel.setEnabled(true)).called(1);

        // Clear interactions to test that no MORE calls happen
        clearInteractions(mockGestureViewModel);

        // Pump again to ensure it's not called multiple times
        await tester.pump();
        await tester.pump();

        // Verify no additional setEnabled calls were made
        verifyNever(mockGestureViewModel.setEnabled(any));
      });

      testWidgets('switching tabs does not affect gesture state',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        // Clear the initial setEnabled(true) call
        clearInteractions(mockGestureViewModel);

        // Switch to Recordings tab
        await tester.tap(find.text('Recordings'));
        await tester.pumpAndSettle();

        // Verify gestures are not changed when switching tabs
        verifyNever(mockGestureViewModel.setEnabled(any));

        // Switch back to Sessions tab
        await tester.tap(find.text('Sessions'));
        await tester.pumpAndSettle();

        // Still no gesture state changes
        verifyNever(mockGestureViewModel.setEnabled(any));
      });

      testWidgets('re-enables gestures when view is recreated',
          (WidgetTester tester) async {
        // First instance
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        verify(mockGestureViewModel.setEnabled(true)).called(1);

        // Navigate away and back (recreate the widget)
        await tester.pumpWidget(Container());
        await tester.pumpAndSettle();

        clearInteractions(mockGestureViewModel);

        // Create new instance
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        // Verify gestures are enabled again
        verify(mockGestureViewModel.setEnabled(true)).called(1);
      });

      testWidgets('PopScope is configured with canPop true',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildBablefishView());
        await tester.pumpAndSettle();

        // Find the PopScope widget
        final popScope = tester.widget<PopScope>(find.byType(PopScope));

        // Verify canPop is true (allows back navigation)
        expect(popScope.canPop, true);

        // Verify callback is set
        expect(popScope.onPopInvokedWithResult, isNotNull);
      });
    });
  });
}

