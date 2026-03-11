import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/recording_view.dart';

import '../test_helper.dart';
import '../test_helper.mocks.dart';

/// Creates a minimal valid WAV file (0.1s silence) in the system temp directory.
/// No external assets or rootBundle needed.
Future<String> getTestAudioPath() async {
  const int sampleRate = 16000;
  const int numChannels = 1;
  const int bitsPerSample = 16;
  const int numSamples = 1600; // 0.1 seconds
  const int dataSize = numSamples * (bitsPerSample ~/ 8);

  final header = ByteData(44);
  // RIFF header
  header.setUint8(0, 0x52); // R
  header.setUint8(1, 0x49); // I
  header.setUint8(2, 0x46); // F
  header.setUint8(3, 0x46); // F
  header.setUint32(4, 36 + dataSize, Endian.little);
  header.setUint8(8, 0x57); // W
  header.setUint8(9, 0x41); // A
  header.setUint8(10, 0x56); // V
  header.setUint8(11, 0x45); // E
  // fmt sub-chunk
  header.setUint8(12, 0x66); // f
  header.setUint8(13, 0x6D); // m
  header.setUint8(14, 0x74); // t
  header.setUint8(15, 0x20); // ' '
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, numChannels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(
      28, sampleRate * numChannels * (bitsPerSample ~/ 8), Endian.little);
  header.setUint16(32, numChannels * (bitsPerSample ~/ 8), Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  // data sub-chunk
  header.setUint8(36, 0x64); // d
  header.setUint8(37, 0x61); // a
  header.setUint8(38, 0x74); // t
  header.setUint8(39, 0x61); // a
  header.setUint32(40, dataSize, Endian.little);

  final wavBytes = Uint8List(44 + dataSize);
  wavBytes.setRange(0, 44, header.buffer.asUint8List());
  // Remaining bytes are zeros = silence

  final file = File('${Directory.systemTemp.path}/test_audio.wav');
  await file.writeAsBytes(wavBytes);
  return file.path;
}

void main() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  final audioPath = await getTestAudioPath();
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

    final validPathRecording = Recording(
      id: 'rec-1',
      title: 'Test Recording',
      partnerName: 'Alice',
      startTime: DateTime(2026, 3, 10, 14, 0),
      endTime: DateTime(2026, 3, 10, 14, 30),
      isFavourite: false,
      transcript: 'You: Hello\nPartner: Hi there',
      audioFilePath: audioPath,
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

    group('Recording', () {
      testWidgets('is loaded with invalid file path',
          (WidgetTester tester) async {
        final fakeAudioFilePath = Recording(
          id: 'rec-1',
          title: 'Test Recording',
          partnerName: 'Alice',
          startTime: DateTime(2026, 3, 10, 14, 0),
          endTime: DateTime(2026, 3, 10, 14, 30),
          isFavourite: false,
          transcript: 'You: Hello\nPartner: Hi there',
          audioFilePath: 'my/file/path/ai4lt/xD',
        );
        await tester.pumpWidget(buildRecordingPage(fakeAudioFilePath));
        await tester.pump();

        // Shows Recording Page
        expect(find.text('Test Recording'), findsOneWidget);

        // No Crash
        expect(tester.takeException(), isNull);
      });
    });

    group('Audio controls', () {
      testWidgets('hides audio controls when no audio file',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        // No slider or play buttons when audioFilePath is empty
        expect(find.byType(Slider), findsNothing);
        expect(find.byIcon(Icons.play_arrow), findsNothing);
        expect(find.byIcon(Icons.replay_10), findsNothing);
        expect(find.byIcon(Icons.forward_10), findsNothing);
        // Shows Recording Page
        expect(find.text('Test Recording'), findsOneWidget);
      });

      testWidgets('renders without crash when audio file exists',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        // Page renders without crashing even with a valid audio path
        expect(find.text('Test Recording'), findsOneWidget);
      });

      testWidgets('shows audio controls when audio file exists',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        // Audio controls should be rendered when audioFilePath is not empty
        expect(find.byIcon(Icons.play_arrow), findsOneWidget);
        expect(find.byIcon(Icons.replay_10), findsOneWidget);
        expect(find.byIcon(Icons.forward_10), findsOneWidget);
      });

      testWidgets('shows slider when audio file exists',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        expect(find.byType(Slider), findsOneWidget);
      });

      testWidgets('shows time labels when audio file exists',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        // Default position and duration are both 00:00:00 (padLeft to 8 chars)
        expect(find.text('00:00:00'), findsWidgets);
      });

      testWidgets('seek backward button is tappable',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        await tester.tap(find.byIcon(Icons.replay_10));
        await tester.pump();

        expect(tester.takeException(), isNull);
      });

      testWidgets('seek forward button is tappable',
          (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        await tester.tap(find.byIcon(Icons.forward_10));
        await tester.pump();

        expect(tester.takeException(), isNull);
      });

      testWidgets('play button is tappable', (WidgetTester tester) async {
        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        await tester.tap(find.byIcon(Icons.play_arrow));
        await tester.pump();

        // No crash expected (player may fail silently in tests)
        expect(find.text('Test Recording'), findsOneWidget);
      });

      testWidgets('shows audio controls in landscape when audio file exists',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        // Audio controls should also render in landscape
        expect(find.byIcon(Icons.play_arrow), findsOneWidget);
        expect(find.byIcon(Icons.replay_10), findsOneWidget);
        expect(find.byIcon(Icons.forward_10), findsOneWidget);
        expect(find.byType(Slider), findsOneWidget);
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

      testWidgets('shows metadata in landscape', (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.textContaining('Mar 10, 2026'), findsOneWidget);
        expect(find.text('Partner: Alice'), findsOneWidget);
      });

      testWidgets('shows transcript content in landscape',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.textContaining('Hello'), findsOneWidget);
        expect(find.textContaining('Hi there'), findsOneWidget);
        expect(find.byIcon(Icons.mic), findsWidgets);
        expect(find.byIcon(Icons.translate), findsOneWidget);
      });

      testWidgets('shows empty transcript state in landscape',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        when(mockRecordingViewModel.recordings)
            .thenReturn([emptyTranscriptRecording]);

        await tester.pumpWidget(buildRecordingPage(emptyTranscriptRecording));
        await tester.pump();

        expect(find.text('No transcript available'), findsOneWidget);
        expect(find.byIcon(Icons.speaker_notes_off), findsOneWidget);
      });

      testWidgets('hides audio controls in landscape when no audio file',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildRecordingPage(testRecording));
        await tester.pump();

        expect(find.byType(Slider), findsNothing);
        expect(find.byIcon(Icons.play_arrow), findsNothing);
        expect(find.byIcon(Icons.replay_10), findsNothing);
        expect(find.byIcon(Icons.forward_10), findsNothing);
      });

      testWidgets('seek buttons work in landscape',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        await tester.tap(find.byIcon(Icons.replay_10));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.forward_10));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });

      testWidgets('play button is tappable in landscape',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        // Just verify the button exists — tapping play starts internal
        // AudioPlayer timers that cannot be cleaned up in unit tests.
        expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      });

      testWidgets('shows time labels in landscape when audio file exists',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        when(mockRecordingViewModel.recordings)
            .thenReturn([validPathRecording]);

        await tester.pumpWidget(buildRecordingPage(validPathRecording));
        await tester.pump();

        expect(find.text('00:00:00'), findsWidgets);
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
