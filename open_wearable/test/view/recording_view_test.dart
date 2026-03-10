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
  });
}
