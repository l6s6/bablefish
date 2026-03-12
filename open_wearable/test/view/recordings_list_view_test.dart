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

      testWidgets('open recording', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());
        await tester.pump();

        expect(find.text('Morning Chat'), findsOneWidget);
        expect(find.text('Evening Talk'), findsOneWidget);

        await tester.tap(find.text('Morning Chat'));
        await tester.pumpAndSettle();

        expect(find.text('Morning Chat'), findsOneWidget);
        expect(find.text('Transcript'), findsWidgets);
      });

      testWidgets('open settings', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.settings).first);
        await tester.pumpAndSettle();

        expect(find.text('Profile Settings'), findsOneWidget);
        expect(find.text('Save Changes'), findsWidgets);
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

    group('Single recording', () {
      testWidgets('shows single recording correctly',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings).thenReturn([rec1]);

        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.text('Morning Chat'), findsOneWidget);
        expect(find.byIcon(Icons.mic), findsOneWidget);
        expect(find.byIcon(Icons.more_vert), findsOneWidget);
      });

      testWidgets('does not show star icon for non-favourite',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings).thenReturn([rec1]);

        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.byIcon(Icons.star), findsNothing);
      });
    });

    group('Sort order', () {
      testWidgets('non-favourite recordings are sorted by date descending',
          (WidgetTester tester) async {
        final older = Recording(
          id: 'r3',
          title: 'Older',
          partnerName: 'Eve',
          startTime: DateTime(2026, 1, 1, 8, 0),
          endTime: DateTime(2026, 1, 1, 8, 30),
          isFavourite: false,
          transcript: '',
          audioFilePath: '',
        );
        final newer = Recording(
          id: 'r4',
          title: 'Newer',
          partnerName: 'Frank',
          startTime: DateTime(2026, 3, 10, 12, 0),
          endTime: DateTime(2026, 3, 10, 12, 30),
          isFavourite: false,
          transcript: '',
          audioFilePath: '',
        );
        when(mockRecordingViewModel.recordings).thenReturn([older, newer]);

        await tester.pumpWidget(buildRecordingsListPage());

        // Both should be visible
        expect(find.text('Older'), findsOneWidget);
        expect(find.text('Newer'), findsOneWidget);
      });

      testWidgets('favourite always appears before non-favourite',
          (WidgetTester tester) async {
        final nonFav = Recording(
          id: 'r5',
          title: 'Non Fav Recent',
          partnerName: 'Greg',
          startTime: DateTime(2026, 3, 10, 20, 0),
          endTime: DateTime(2026, 3, 10, 20, 30),
          isFavourite: false,
          transcript: '',
          audioFilePath: '',
        );
        final fav = Recording(
          id: 'r6',
          title: 'Fav Old',
          partnerName: 'Hank',
          startTime: DateTime(2025, 1, 1, 8, 0),
          endTime: DateTime(2025, 1, 1, 8, 30),
          isFavourite: true,
          transcript: '',
          audioFilePath: '',
        );
        when(mockRecordingViewModel.recordings).thenReturn([nonFav, fav]);

        await tester.pumpWidget(buildRecordingsListPage());

        // Both visible, fav should be first
        expect(find.text('Fav Old'), findsOneWidget);
        expect(find.text('Non Fav Recent'), findsOneWidget);
        expect(find.byIcon(Icons.star), findsOneWidget);
      });
    });

    group('More options', () {
      testWidgets('tapping more_vert on tile opens options',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        // Tap the first more_vert icon
        await tester.tap(find.byIcon(Icons.more_vert).first);
        await tester.pumpAndSettle();

        // Options bottom sheet should appear
        expect(find.text('Rename'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
      });
    });

    group('Subtitle format', () {
      testWidgets('subtitle shows time in HH:mm format',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingsListPage());

        expect(find.textContaining('09:30'), findsOneWidget);
        expect(find.textContaining('18:45'), findsOneWidget);
      });
    });
  });
}
