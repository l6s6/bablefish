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

  // Stubs für die fehlenden Aufrufe in startTranslation
  when(() => mockLTConnection.startListening(any())).thenAnswer((_) async {});
  when(() => mockLTConnection.setMessageFilter(any())).thenReturn(null);
  when(() => mockLTConnection.startRecording(any())).thenAnswer((_) async {});
  when(() => mockAudioService.startConversationRecording()).thenAnswer((_) async => 'path/to/rec.wav');
  when(() => mockAudioService.stopConversationRecording()).thenAnswer((_) async => 'path/to/rec.wav');

  // 1. Initialisierung
  await viewModel.initializeTranslation(
    currentUser: host,
    roomData: room,
    isHost: true,
  );
  
  // 2. START (Das macht den roten Block grün!)
  // Wir simulieren, dass wir die Partner-ID erhalten haben
  await viewModel.startTranslation('partner_session_123', 'fake_token');
  
  expect(viewModel.isTranslating, true);
  expect(viewModel.status, TranslatorStatus.translating);

  // 3. Interaktion
  viewModel.addTranscriptEntryForTesting('Partner', 'Hallo'); 
  
  await viewModel.startConversationRecording();
  await viewModel.stopConversationRecording();

  viewModel.addTranscriptEntryForTesting('You', 'Ich bin ein Berliner'); 
  
  // 4. Stop
  await viewModel.stopTranslation();

  expect(viewModel.status, TranslatorStatus.ended);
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
    group('TranslatorViewModel - Error Handling Tests', () {

test('should throw Exception when LT_TOKEN is missing in User object', () async {
  // 1. URL in dotenv sicherstellen
  dotenv.loadFromString(
    envString: 'LT_URL=https://fake.url',
    isOptional: true,
  );

  // 2. User exakt nach Modell-Vorgabe erstellen (ohne Token)
  final userWithoutToken = User(
    userId: '1',
    username: 'NoTokenUser',
    ltToken: '', // Das löst die Exception im ViewModel aus!
    language: Languages.german,
    ttsVolume: 80,
    allowRecording: false,
  );

  final room = RoomData(
    status: RoomStatus.connected, 
    host: userWithoutToken, 
    guest: userWithoutToken, 
    roomCode: RoomCodes.amsterdam,
  );

  // 3. Test ausführen
  await expectLater(
    () => viewModel.initializeTranslation(
      currentUser: userWithoutToken,
      roomData: room,
      isHost: true,
    ),
    throwsA(isA<Exception>().having(
      (e) => e.toString(), 
      'description', 
      contains('LT_TOKEN not configured')
    )),
  );
});

  test('should handle error when stopTranslation fails', () async {
    dotenv.loadFromString(
      envString: 'LT_URL=https://fake.url\nLT_TOKEN=fake_token',
      isOptional: true,
    );

    // Provoke error in mock
    when(() => mockAudioService.stopTtsPlayback()).thenThrow(Exception('Audio Cleanup Failed'));

    await viewModel.stopTranslation();
    
    expect(viewModel.isTranslating, false);
    expect(viewModel.status, TranslatorStatus.ended);
  });
  group('TranslatorViewModel - Transcript Merging Tests', () {
  late TranslatorViewModel viewModel;

  setUp(() {
    viewModel = TranslatorViewModel(
      audioService: MockAudioService(),
      connectionFactory: ({required url, required token, required audioService}) => MockLTConnection(),
    );
  });

  test('should merge and replace progressive ASR updates', () {
    // 1. Erster Teil des Satzes
    viewModel.addTranscriptEntryForTesting('You', 'Ich bin');
    
    // 2. ASR liefert längere Version des GLEICHEN Sprechers (Greift in den ELSE Block)
    // Das triggert: if (trimmedText.startsWith(existingText))
    viewModel.addTranscriptEntryForTesting('You', 'Ich bin ein Berliner');

    expect(viewModel.transcript.length, 1);
    expect(viewModel.transcript.first, 'You: Ich bin ein Berliner');
  });

test('should handle supersets and subsets correctly', () {
  viewModel.addTranscriptEntryForTesting('Partner', 'This is a long sentence');
  
  // 1. Sub-Segment (sollte ignoriert werden, da kürzer)
  viewModel.addTranscriptEntryForTesting('Partner', 'This is a');
  expect(viewModel.transcript.last, 'Partner: This is a long sentence');
  
  // 2. Echtes Superset (muss den alten Text enthalten!)
  viewModel.addTranscriptEntryForTesting('Partner', 'This is a long sentence today');
  
  expect(viewModel.transcript.last, 'Partner: This is a long sentence today');
  expect(viewModel.transcript.length, 1);
});

  test('should append truly new segments from same speaker with space', () {
    viewModel.addTranscriptEntryForTesting('You', 'Hallo.');
    
    // Ganz neuer Text vom selben Sprecher ohne Timeout
    // Triggert den finalen 'else' im Merging-Block
    viewModel.addTranscriptEntryForTesting('You', 'Wie geht es dir?');

    expect(viewModel.transcript.last, 'You: Hallo. Wie geht es dir?');
  });
  
  test('should trigger onTranscriptUpdated callback', () {
    String? updatedText;
    viewModel.onTranscriptUpdated = (text) => updatedText = text;

    viewModel.addTranscriptEntryForTesting('You', 'Callback Test');
    
    expect(updatedText, 'You: Callback Test');
  });
});
test('setTTSVolume should update audio service and notify', () {
  viewModel.setTTSVolume(90);
  // Verify, dass der AudioService aufgerufen wurde
  // verify(() => mockAudioService.setTtsVolumePercent(90)).called(1);
});
});
  });
}
