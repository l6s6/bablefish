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
  });
}
