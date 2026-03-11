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

class MockAudioService extends Mock implements AudioService {}
class MockLTConnection extends Mock implements LTConnection {}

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

    // Hilfsfunktion für vollständige User-Objekte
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

    setUp(() async{

      mockAudioService = MockAudioService();
      mockLTConnection = MockLTConnection();

      viewModel = TranslatorViewModel(
        audioService: mockAudioService,
        connectionFactory: ({required url, required token, required audioService}) => mockLTConnection,
      );

      when(() => mockAudioService.init()).thenAnswer((_) async {});
      
      // Stubbing für startSession, da es in initializeTranslation awaited wird
      when(() => mockLTConnection.startSession(
        sourceLanguage: any(named: 'sourceLanguage'),
        targetLanguage: any(named: 'targetLanguage'),
      )).thenAnswer((_) async => 'fake_session_id');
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
              .amsterdam, // Hier einen beliebigen Wert aus deinem RoomCodes Enum einsetzen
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
          roomCode: RoomCodes.amsterdam, // Auch hier ergänzen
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

        // 1. Erster Satz
        viewModel.addTranscriptEntryForTesting('You', 'Hello');

        // 2. Warte 4 Sekunden (länger als der 3s Timeout)
        async.elapse(const Duration(seconds: 10));

        async.flushMicrotasks();

        // 3. Gleicher Sprecher, neuer Satz
        viewModel.addTranscriptEntryForTesting('You', 'Is anyone there?');

        // Erwartung: 2 Einträge statt Zusammenführung, da Zeit abgelaufen
        expect(viewModel.transcript.length, 2);
      });
    });
  });
}
