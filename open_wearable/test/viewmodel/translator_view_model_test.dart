import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fake_async/fake_async.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/translator_view_model.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/lt_connection.dart';
import 'package:record/record.dart';

class MockAudioService extends Mock implements AudioService {}
class MockLTConnection extends Mock implements LTConnection {}
class MockInputDevice extends Mock implements InputDevice {}

void main() {
  setUpAll(() async {

dotenv.loadFromString(
      envString: 'LT_URL=https://fake.url\nLT_TOKEN=fake_token',
      isOptional: true,
    );

    registerFallbackValue(Languages.english);
    registerFallbackValue(RoomStatus.waiting);
    registerFallbackValue(TranslatorStatus.ready);
  });

  group('TranslatorViewModel - Extended Tests', () {
    late TranslatorViewModel viewModel;
    late MockAudioService mockAudioService;
    late MockLTConnection mockLTConnection;

    // Helper function for complete user objects
    User createTestUser({required String id, required String name, required Languages lang}) {
      return User(
        userId: id,
        username: name,
        language: lang,
        ltToken: 'fake_token',
        ttsVolume: 50,
        allowRecording: true,
      );
    }

setUp(() async {
  mockAudioService = MockAudioService();
  mockLTConnection = MockLTConnection();

  viewModel = TranslatorViewModel(
    audioService: mockAudioService,
    connectionFactory: ({required url, required token, required audioService}) => mockLTConnection,
  );

  when(() => mockAudioService.init()).thenAnswer((_) async {});
  when(() => mockAudioService.stopTtsPlayback()).thenAnswer((_) async {});
  
  when(() => mockLTConnection.startSession(
    sourceLanguage: any(named: 'sourceLanguage'),
    targetLanguage: any(named: 'targetLanguage'),
  )).thenAnswer((_) async => 'fake_session_id');
  
  // Standard stub for the microphone,
  // so that the other tests don't crash
  final mockMic = MockInputDevice();
  when(() => mockAudioService.getCurrentMicrophone()).thenReturn(mockMic);
  when(() => mockLTConnection.endSession()).thenAnswer((_) async {});
});

test('Full Lifecycle: Start, Partner Interaction, Recording and Stop', () async {
  final host = createTestUser(id: '1', name: 'Host', lang: Languages.german);
  final room = RoomData(
    status: RoomStatus.connected,
    host: host,
    guest: host,
    roomCode: RoomCodes.amsterdam,
  );

  // Stubs for Recording
  when(() => mockAudioService.startConversationRecording()).thenAnswer((_) async => 'path/to/rec.wav');
  when(() => mockAudioService.stopConversationRecording()).thenAnswer((_) async => 'path/to/rec.wav');

  // Act: Start
  await viewModel.initializeTranslation(
    currentUser: host,
    roomData: room,
    isHost: true,
  );
  
  // Simulate partner input
  viewModel.addTranscriptEntryForTesting('Partner', 'Hallo'); 
  
  // Recording
  await viewModel.startConversationRecording();
  expect(viewModel.conversationRecordingPath, 'path/to/rec.wav');
  await viewModel.stopConversationRecording();

  // ASR Logi (Progressive Update)
  viewModel.addTranscriptEntryForTesting('You', 'Ich bin');
  viewModel.addTranscriptEntryForTesting('You', 'Ich bin ein Berliner'); 
  
  // Prüfung: "Ich bin" sollte durch "Ich bin ein Berliner" ersetzt worden sein
  // Erwartet: [Partner: Hallo, You: Ich bin ein Berliner] -> Länge 2
  expect(viewModel.transcript.length, 2);
  expect(viewModel.transcript.last, contains('Berliner'));

  // Act: Stop
  await viewModel.stopTranslation();

  // Verify
  expect(viewModel.status, TranslatorStatus.ended);
  verify(() => mockLTConnection.endSession()).called(1);
});

    test('pauseAudio should update status to muted and notify connection', () async {
      // 1. Mock environment variables

      final host = createTestUser(id: '1', name: 'Host', lang: Languages.german);
      final guest = createTestUser(id: '2', name: 'Guest', lang: Languages.english);

      // 2. Initialize (this sets _ltConnection inside the VM)
      await viewModel.initializeTranslation(
        currentUser: host,
        roomData: RoomData(
          status: RoomStatus.connected,
          host: host,
          guest: guest,
          roomCode: RoomCodes
              .amsterdam,
        ),
        isHost: true,
      );

      // 3. Act
      viewModel.pauseAudio();

      // 4. Verify
      expect(viewModel.status, TranslatorStatus.muted);
      verify(() => mockLTConnection.pauseAudio()).called(1);
    });

    test('unpauseAudio should return status to translating', () async {
      final host = createTestUser(id: '1', name: 'Host', lang: Languages.german);
      
      await viewModel.initializeTranslation(
        currentUser: host,
        roomData: RoomData(
          status: RoomStatus.connected,
          host: host,
          guest: host,
          roomCode: RoomCodes.amsterdam,
        ),
        isHost: true,
      );

      when(() => mockLTConnection.unpauseAudio()).thenReturn(null);
      
      viewModel.unpauseAudio();
      
      expect(viewModel.status, TranslatorStatus.translating);
      verify(() => mockLTConnection.unpauseAudio()).called(1);
    });

    test('clearTranscript should reset everything', () {
      viewModel.addTranscriptEntryForTesting('You', 'Test');
      expect(viewModel.transcript, isNotEmpty);

      viewModel.clearTranscript();

      expect(viewModel.transcript, isEmpty);
    });

    test('should create new entry after grouping timeout even for same speaker', () {
      fakeAsync((async) {
        viewModel.clearTranscript();

        viewModel.addTranscriptEntryForTesting('You', 'Hello');

        async.elapse(const Duration(seconds: 10));

        async.flushMicrotasks();

        // 3. Same speaker, new sentence
        viewModel.addTranscriptEntryForTesting('You', 'Is anyone there?');

        // Expectation: 2 entries instead of merging, as time has expired.
        expect(viewModel.transcript.length, 2);
      });
    });
  });
}
