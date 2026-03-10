import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/recording_view.dart';

import '../test_helper.dart';
import '../test_helper.mocks.dart';

void main() {
  group('RecordingPage', () {
    late MockRecordingViewModel mockRecordingViewModel;

    final testRecording = Recording(
      id: 'rec-1',
      title: 'Test Recording',
      partnerName: 'Alice',
      startTime: DateTime(2026, 3, 10, 14, 0),
      endTime: DateTime(2026, 3, 10, 14, 30),
      isFavourite: false,
      transcript: 'You: Hello\nPartner: Hi there',
      audioFilePath: '',
    );

    final emptyTranscriptRecording = Recording(
      id: 'rec-2',
      title: 'Empty Recording',
      partnerName: 'Bob',
      startTime: DateTime(2026, 3, 10, 10, 0),
      endTime: DateTime(2026, 3, 10, 10, 15),
      isFavourite: true,
      transcript: '',
      audioFilePath: '',
    );

    setUp(() {
      mockRecordingViewModel = MockRecordingViewModel();
      when(mockRecordingViewModel.recordings).thenReturn([testRecording]);
    });

    Widget buildRecordingPage(Recording recording) => buildWithProviders(
          RecordingPage(recording: recording),
          recordingViewModel: mockRecordingViewModel,
        );

    group('AppBar', () {
      testWidgets('shows recording title', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.text('Test Recording'), findsOneWidget);
      });

      testWidgets('shows more options button', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.byIcon(Icons.more_vert), findsOneWidget);
      });
    });

    group('Metadata', () {
      testWidgets('shows partner name label', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.text('Partner: Alice'), findsOneWidget);
      });

      testWidgets('shows date and time range', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        // Date line: "Mar 10, 2026 14:00 - 14:30"
        expect(find.textContaining('Mar 10, 2026'), findsOneWidget);
      });
    });

    group('Transcript', () {
      testWidgets('shows Transcript header', (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.text('Transcript'), findsOneWidget);
        expect(find.byIcon(Icons.article), findsOneWidget);
      });

      testWidgets('shows transcript messages with correct icons',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.textContaining('Hello'), findsOneWidget);
        expect(find.textContaining('Hi there'), findsOneWidget);
        expect(find.byIcon(Icons.mic), findsWidgets);
        expect(find.byIcon(Icons.translate), findsOneWidget);
      });

      testWidgets('replaces Partner: with actual partner name',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.textContaining('Alice:'), findsOneWidget);
      });

      testWidgets('shows empty state when no transcript',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings)
            .thenReturn([emptyTranscriptRecording]);

        await tester.pumpWidget(buildRecordingPage(emptyTranscriptRecording));
        await tester.pump();

        expect(find.text('No transcript available'), findsOneWidget);
        expect(find.byIcon(Icons.speaker_notes_off), findsOneWidget);
      });
    });

    group('Audio controls (no audio file)', () {
      testWidgets('hides audio controls when no audio file',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        // No slider or play buttons when audioFilePath is empty
        expect(find.byType(Slider), findsNothing);
        expect(find.byIcon(Icons.play_arrow), findsNothing);
        expect(find.byIcon(Icons.replay_10), findsNothing);
        expect(find.byIcon(Icons.forward_10), findsNothing);
      });
    });

    group('Transcript — multiple message types', () {
      testWidgets('shows generic message with text_fields icon',
          (WidgetTester tester) async {
        final genericRec = Recording(
          id: 'rec-3',
          title: 'Generic',
          partnerName: 'Carol',
          startTime: DateTime(2026, 3, 10, 9, 0),
          endTime: DateTime(2026, 3, 10, 9, 30),
          isFavourite: false,
          transcript: 'System: Connected',
          audioFilePath: '',
        );
        when(mockRecordingViewModel.recordings).thenReturn([genericRec]);

        await tester.pumpWidget(buildRecordingPage(genericRec));
        await tester.pump();

        expect(find.text('System: Connected'), findsOneWidget);
        expect(find.byIcon(Icons.text_fields), findsOneWidget);
      });

      testWidgets('shows multiple transcript lines correctly',
          (WidgetTester tester) async {
        final multiRec = Recording(
          id: 'rec-4',
          title: 'Multi',
          partnerName: 'Dan',
          startTime: DateTime(2026, 3, 10, 12, 0),
          endTime: DateTime(2026, 3, 10, 12, 30),
          isFavourite: false,
          transcript: 'You: Hello\nPartner: Hi\nYou: How are you?',
          audioFilePath: '',
        );
        when(mockRecordingViewModel.recordings).thenReturn([multiRec]);

        await tester.pumpWidget(buildRecordingPage(multiRec));
        await tester.pump();

        expect(find.textContaining('Hello'), findsOneWidget);
        expect(find.textContaining('Dan:'), findsOneWidget);
        expect(find.textContaining('How are you?'), findsOneWidget);
        // 2 mic icons (You lines) + 1 translate icon (Partner line)
        expect(find.byIcon(Icons.translate), findsOneWidget);
      });
    });

    group('More options', () {
      testWidgets('tapping more_vert opens options bottom sheet',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();

        // Bottom sheet options should appear
        expect(find.text('Rename'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
        expect(find.text('Export'), findsOneWidget);
      });
    });

    group('Layout structure', () {
      testWidgets('shows divider between header and transcript',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.byType(Divider), findsOneWidget);
      });

      testWidgets('shows time format as 00:00:00 when no audio',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        // No audio controls are shown when audioFilePath is empty,
        // so no time text should appear
        expect(find.text('00:00:00'), findsNothing);
      });
    });

    group('Landscape layout', () {
      testWidgets('renders in landscape without overflow',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        // Should still show title and transcript
        expect(find.text('Test Recording'), findsOneWidget);
        expect(find.text('Transcript'), findsOneWidget);
        expect(find.text('Partner: Alice'), findsOneWidget);
      });
    });

    group('Recording updates via ViewModel', () {
      testWidgets('falls back to widget recording when not found in ViewModel',
          (WidgetTester tester) async {
        // ViewModel returns empty list — falls back to widget._recording
        when(mockRecordingViewModel.recordings).thenReturn([]);

        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        // Still shows the original recording data
        expect(find.text('Test Recording'), findsOneWidget);
      });
    });
  });
}
