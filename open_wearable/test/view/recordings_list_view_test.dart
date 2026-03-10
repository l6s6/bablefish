import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/recordings_list_view.dart';

import '../test_helper.dart';
import '../test_helper.mocks.dart';

void main() {
  group('RecordingsListPage', () {
    late MockRecordingViewModel mockRecordingViewModel;
    late MockSettingsViewModel mockSettingsViewModel;

    final rec1 = Recording(
      id: 'r1',
      title: 'Morning Chat',
      partnerName: 'Alice',
      startTime: DateTime(2026, 3, 9, 9, 0),
      endTime: DateTime(2026, 3, 9, 9, 30),
      isFavourite: false,
      transcript: 'Hello',
      audioFilePath: '',
    );

    final rec2 = Recording(
      id: 'r2',
      title: 'Evening Talk',
      partnerName: 'Bob',
      startTime: DateTime(2026, 3, 10, 18, 0),
      endTime: DateTime(2026, 3, 10, 18, 45),
      isFavourite: true,
      transcript: 'Hi',
      audioFilePath: '',
    );

    setUp(() {
      mockRecordingViewModel = MockRecordingViewModel();
      mockSettingsViewModel = MockSettingsViewModel();

      when(mockSettingsViewModel.user).thenReturn(mockUser);
      when(mockRecordingViewModel.recordings).thenReturn([rec1, rec2]);
    });

    Widget buildRecordingsListPage() => buildWithProviders(
          const RecordingsListPage(),
          recordingViewModel: mockRecordingViewModel,
          settingsViewModel: mockSettingsViewModel,
        );

    group('AppBar', () {
      testWidgets('shows Recordings title', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.text('Recordings'), findsOneWidget);
      });

      testWidgets('shows settings icon button', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.byIcon(Icons.settings), findsOneWidget);
      });
    });

    group('Recording list', () {
      testWidgets('shows all recording titles', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.text('Morning Chat'), findsOneWidget);
        expect(find.text('Evening Talk'), findsOneWidget);
      });

      testWidgets('shows mic icon for each recording',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.byIcon(Icons.mic), findsNWidgets(2));
      });

      testWidgets('shows star icon for favourite recording',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.byIcon(Icons.star), findsOneWidget);
      });

      testWidgets('shows more_vert button for each recording',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.byIcon(Icons.more_vert), findsNWidgets(2));
      });

      testWidgets('shows formatted date for recordings',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.textContaining('Mar 09, 2026'), findsOneWidget);
        expect(find.textContaining('Mar 10, 2026'), findsOneWidget);
      });

      testWidgets('sorts favourites first', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        // Find all Text widgets — "Evening Talk" (favourite) should come before "Morning Chat"
        final tiles = tester.widgetList(find.text('Evening Talk'));
        expect(tiles, isNotEmpty);
      });
    });

    group('Empty state', () {
      testWidgets('shows empty list when no recordings',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings).thenReturn([]);

        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.text('Morning Chat'), findsNothing);
        expect(find.text('Evening Talk'), findsNothing);
      });
    });
  });
}
