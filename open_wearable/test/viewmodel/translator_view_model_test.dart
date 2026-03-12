import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/lt_connection.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/translator_view_model.dart';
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
    registerFallbackValue(Uint8List(0));
  });

  group('TranslatorViewModel - Extended Tests', () {
    late TranslatorViewModel viewModel;
    late MockAudioService mockAudioService;
    late MockLTConnection mockLTConnection;

    // Helper function for complete user objects
    User createTestUser({
      required String id,
      required String name,
      required Languages lang,
    }) {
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
        connectionFactory: ({
          required url,
          required token,
          required audioService,
        }) =>
            mockLTConnection,
      );

      when(() => mockAudioService.init()).thenAnswer((_) async {});
      when(() => mockAudioService.stopTtsPlayback()).thenAnswer((_) async {});

      when(
        () => mockLTConnection.startSession(
          sourceLanguage: any(named: 'sourceLanguage'),
          targetLanguage: any(named: 'targetLanguage'),
        ),
      ).thenAnswer((_) async => 'fake_session_id');

      // Standard stub for the microphone,
      // so that the other tests don't crash
      final mockMic = MockInputDevice();
      when(() => mockAudioService.getCurrentMicrophone()).thenReturn(mockMic);
      when(() => mockLTConnection.endSession()).thenAnswer((_) async {});
    });

    test('Full Lifecycle: Start, Partner Interaction, Recording and Stop',
        () async {
      final host =
          createTestUser(id: '1', name: 'Host', lang: Languages.german);
      final room = RoomData(
        status: RoomStatus.connected,
        host: host,
        guest: host,
        roomCode: RoomCodes.amsterdam,
      );

      when(() => mockLTConnection.startListening(any()))
          .thenAnswer((_) async {});
      when(() => mockLTConnection.setMessageFilter(any())).thenReturn(null);
      when(() => mockLTConnection.startRecording(any()))
          .thenAnswer((_) async {});
      when(() => mockAudioService.startConversationRecording())
          .thenAnswer((_) async => 'path/to/rec.wav');
      when(() => mockAudioService.stopConversationRecording())
          .thenAnswer((_) async => 'path/to/rec.wav');

      await viewModel.initializeTranslation(
        currentUser: host,
        roomData: room,
        isHost: true,
      );

      await viewModel.startTranslation('partner_session_123', 'fake_token');

      expect(viewModel.isTranslating, true);
      expect(viewModel.status, TranslatorStatus.translating);

      viewModel.addTranscriptEntryForTesting('Partner', 'Hallo');

      await viewModel.startConversationRecording();
      await viewModel.stopConversationRecording();

      viewModel.addTranscriptEntryForTesting('You', 'Ich bin ein Berliner');

      await viewModel.stopTranslation();

      expect(viewModel.status, TranslatorStatus.ended);
    });

    test('pauseAudio should update status to muted and notify connection',
        () async {
      final host =
          createTestUser(id: '1', name: 'Host', lang: Languages.german);
      final guest =
          createTestUser(id: '2', name: 'Guest', lang: Languages.english);

      await viewModel.initializeTranslation(
        currentUser: host,
        roomData: RoomData(
          status: RoomStatus.connected,
          host: host,
          guest: guest,
          roomCode: RoomCodes.amsterdam,
        ),
        isHost: true,
      );

      viewModel.pauseAudio();

      expect(viewModel.status, TranslatorStatus.muted);
      verify(() => mockLTConnection.pauseAudio()).called(1);
    });

    test('unpauseAudio should return status to translating', () async {
      final host =
          createTestUser(id: '1', name: 'Host', lang: Languages.german);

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

    test('should create new entry after grouping timeout even for same speaker',
        () {
      fakeAsync((async) {
        viewModel.clearTranscript();

        viewModel.addTranscriptEntryForTesting('You', 'Hello');

        async.elapse(const Duration(seconds: 10));

        async.flushMicrotasks();

        viewModel.addTranscriptEntryForTesting('You', 'Is anyone there?');

        expect(viewModel.transcript.length, 2);
      });
    });
    group('TranslatorViewModel - Error Handling Tests', () {
      test('should throw Exception when LT_TOKEN is missing in User object',
          () async {
        dotenv.loadFromString(
          envString: 'LT_URL=https://fake.url',
          isOptional: true,
        );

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

        await expectLater(
          () => viewModel.initializeTranslation(
            currentUser: userWithoutToken,
            roomData: room,
            isHost: true,
          ),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'description',
              contains('LT_TOKEN not configured'),
            ),
          ),
        );
      });

      test('should handle error when stopTranslation fails', () async {
        dotenv.loadFromString(
          envString: 'LT_URL=https://fake.url\nLT_TOKEN=fake_token',
          isOptional: true,
        );

        // Provoke error in mock
        when(() => mockAudioService.stopTtsPlayback())
            .thenThrow(Exception('Audio Cleanup Failed'));

        await viewModel.stopTranslation();

        expect(viewModel.isTranslating, false);
        expect(viewModel.status, TranslatorStatus.ended);
      });
      group('TranslatorViewModel - Transcript Merging Tests', () {
        late TranslatorViewModel viewModel;

        setUp(() {
          viewModel = TranslatorViewModel(
            audioService: MockAudioService(),
            connectionFactory: ({
              required url,
              required token,
              required audioService,
            }) =>
                MockLTConnection(),
          );
        });

        test('should merge and replace progressive ASR updates', () {
          viewModel.addTranscriptEntryForTesting('You', 'Ich bin');

          viewModel.addTranscriptEntryForTesting('You', 'Ich bin ein Berliner');

          expect(viewModel.transcript.length, 1);
          expect(viewModel.transcript.first, 'You: Ich bin ein Berliner');
        });

        test('should handle supersets and subsets correctly', () {
          viewModel.addTranscriptEntryForTesting(
            'Partner',
            'This is a long sentence',
          );

          viewModel.addTranscriptEntryForTesting('Partner', 'This is a');
          expect(viewModel.transcript.last, 'Partner: This is a long sentence');

          viewModel.addTranscriptEntryForTesting(
            'Partner',
            'This is a long sentence today',
          );

          expect(
            viewModel.transcript.last,
            'Partner: This is a long sentence today',
          );
          expect(viewModel.transcript.length, 1);
        });

        test('should append truly new segments from same speaker with space',
            () {
          viewModel.addTranscriptEntryForTesting('You', 'Hallo.');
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
      });
      test('Partner Speaking Logic: should handle start, stop and timeout', () {
        fakeAsync((async) {
          bool? partnerSpeakingStatus;
          viewModel.onPartnerSpeakingChanged =
              (status) => partnerSpeakingStatus = status;

          final host =
              createTestUser(id: '1', name: 'Host', lang: Languages.german);

          // Await initialization
          viewModel.initializeTranslation(
            currentUser: host,
            roomData: RoomData(
              status: RoomStatus.connected,
              host: host,
              guest: host,
              roomCode: RoomCodes.amsterdam,
            ),
            isHost: true,
          );

          async.flushMicrotasks();
          final captured =
              verify(() => mockLTConnection.onPartnerActivity = captureAny())
                  .captured;
          final Function(bool) handleSpeaking = captured.first;

          handleSpeaking(true);
          expect(viewModel.isPartnerSpeaking, true);
          expect(partnerSpeakingStatus, true);

          handleSpeaking(false);
          expect(viewModel.isPartnerSpeaking, false);
          expect(partnerSpeakingStatus, false);

          handleSpeaking(true);
          expect(viewModel.isPartnerSpeaking, true);

          async.elapse(const Duration(milliseconds: 1501));

          expect(viewModel.isPartnerSpeaking, false);
          expect(partnerSpeakingStatus, false);
        });
      });
      test('dispose should cancel timer and dispose services', () async {
        final host =
            createTestUser(id: '1', name: 'Host', lang: Languages.german);

        when(() => mockLTConnection.dispose()).thenAnswer((_) async {});
        when(() => mockAudioService.dispose()).thenAnswer((_) async {});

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

        final captured =
            verify(() => mockLTConnection.onPartnerActivity = captureAny())
                .captured;
        final Function(bool) handleSpeaking = captured.first;
        handleSpeaking(true);

        viewModel.dispose();

        verify(() => mockAudioService.dispose()).called(1);
        verify(() => mockLTConnection.dispose()).called(1);
      });
      test(
          'Getter coverage: should return correct values for session and paths',
          () async {
        final host =
            createTestUser(id: '1', name: 'Host', lang: Languages.german);

        when(() => mockLTConnection.startListening(any()))
            .thenAnswer((_) async {});
        when(() => mockLTConnection.setMessageFilter(any())).thenReturn(null);
        when(() => mockLTConnection.startRecording(any()))
            .thenAnswer((_) async {});
        when(() => mockAudioService.startConversationRecording())
            .thenAnswer((_) async => 'path/to/record.wav');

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

        await viewModel.startTranslation('partner_id_123', 'fake_token');
        await viewModel.startConversationRecording();

        expect(viewModel.mySessionId, 'fake_session_id');
        expect(viewModel.partnerSessionId, 'partner_id_123');
        expect(viewModel.conversationRecordingPath, 'path/to/record.wav');
      });
      test('Callback coverage: should handle text, audio and session updates',
          () async {
        final host =
            createTestUser(id: '1', name: 'Host', lang: Languages.german);

        when(() => mockAudioService.playTtsAudio(any()))
            .thenAnswer((_) async {});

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

        final onTextReceived =
            verify(() => mockLTConnection.onTextReceived = captureAny())
                .captured
                .first as Function(String);
        final onTtsReceived =
            verify(() => mockLTConnection.onTtsAudioReceived = captureAny())
                .captured
                .first as Function(Uint8List);
        final onSessionReceived =
            verify(() => mockLTConnection.onSessionIdReceived = captureAny())
                .captured
                .first as Function(String);

        onTextReceived('Test Partner Message');

        final fakeAudio = Uint8List.fromList([0, 1, 2]);
        onTtsReceived(fakeAudio);
        verify(() => mockAudioService.playTtsAudio(fakeAudio)).called(1);

        onSessionReceived('new_session_id');
        expect(viewModel.mySessionId, 'new_session_id');
      });
      group('Initialization Error Paths', () {
        test('should throw if room is not connected', () async {
          final host =
              createTestUser(id: '1', name: 'Host', lang: Languages.german);
          final disconnectedRoom = RoomData(
            status: RoomStatus.waiting,
            host: host,
            guest: null,
            roomCode: RoomCodes.amsterdam,
          );

          expect(
            () => viewModel.initializeTranslation(
              currentUser: host,
              roomData: disconnectedRoom,
              isHost: true,
            ),
            throwsA(
              isA<Exception>().having(
                (e) => e.toString(),
                'msg',
                contains('Wait for partner'),
              ),
            ),
          );
        });

        test('should throw if LT_URL is missing', () async {
          dotenv.loadFromString(envString: 'LT_TOKEN=abc');

          final host =
              createTestUser(id: '1', name: 'Host', lang: Languages.german);
          final room = RoomData(
            status: RoomStatus.connected,
            host: host,
            guest: host,
            roomCode: RoomCodes.amsterdam,
          );

          expect(
            () => viewModel.initializeTranslation(
              currentUser: host,
              roomData: room,
              isHost: true,
            ),
            throwsA(
              isA<Exception>().having(
                (e) => e.toString(),
                'msg',
                contains('LT_URL not configured'),
              ),
            ),
          );
        });
        test(
            'startTranslation should throw if called before initializeTranslation',
            () async {
          final freshViewModel = TranslatorViewModel(
            audioService: MockAudioService(),
            connectionFactory: ({
              required url,
              required token,
              required audioService,
            }) =>
                MockLTConnection(),
          );

          expect(
            () => freshViewModel.startTranslation('partner_123', 'token_123'),
            throwsA(
              isA<Exception>().having(
                (e) => e.toString(),
                'message',
                contains('Call initializeTranslation first'),
              ),
            ),
          );
        });
        test('should fallback to dotenv if ltToken is null', () async {
          dotenv.loadFromString(
            envString: 'LT_URL=https://fake.url\nLT_TOKEN=env_fallback_token',
          );

          when(() => mockLTConnection.startListening(any()))
              .thenAnswer((_) async {});
          when(() => mockLTConnection.startRecording(any()))
              .thenAnswer((_) async {});
          when(() => mockLTConnection.setMessageFilter(any())).thenReturn(null);

          final host =
              createTestUser(id: '1', name: 'Host', lang: Languages.german);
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

          await viewModel.startTranslation('partner_123', null);

          verify(() => mockLTConnection.startListening('partner_123'))
              .called(1);
        });
        test('should handle own ASR text via onOwnAsrReceived callback',
            () async {
          final host =
              createTestUser(id: '1', name: 'Host', lang: Languages.german);

          when(() => mockLTConnection.startListening(any()))
              .thenAnswer((_) async {});
          when(() => mockLTConnection.startRecording(any()))
              .thenAnswer((_) async {});
          when(() => mockLTConnection.setMessageFilter(any())).thenReturn(null);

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

          await viewModel.startTranslation('partner_123', 'fake_token');

          final captured =
              verify(() => mockLTConnection.onTextReceived = captureAny())
                  .captured;

          final Function(String) onOwnTextReceived = captured.last;

          onOwnTextReceived('Ich teste meine eigene Sprache');

          expect(
            viewModel.transcript.last,
            contains('Ich teste meine eigene Sprache'),
          );
          expect(viewModel.transcript.last, startsWith('You:'));
        });
        test('should handle overlapping text and fallback in _addToTranscript',
            () {
          viewModel.addTranscriptEntryForTesting(
            'Partner',
            'ich gehe nach hause',
          );
          viewModel.addTranscriptEntryForTesting(
            'Partner',
            'Und ich gehe nach hause jetzt',
          );

          expect(
            viewModel.transcript.last,
            'Partner: Und ich gehe nach hause jetzt',
          );

          viewModel.addTranscriptEntryForTesting('You', 'Hallo');
          viewModel.addTranscriptEntryForTesting('Partner', 'Wie geht es dir?');

          expect(viewModel.transcript.length, 3);
          expect(viewModel.transcript[1], 'You: Hallo');
          expect(viewModel.transcript[2], 'Partner: Wie geht es dir?');
        });
        test(
            'should cover fallback in _addToTranscript when prefix does not match',
            () {
          viewModel.addTranscriptEntryForTesting('Partner', 'Hallo');
          viewModel.addTranscriptEntryForTesting('You', 'Hi');
          viewModel.addTranscriptEntryForTesting('Partner', 'Wie gehts?');

          expect(viewModel.transcript.last, 'Partner: Wie gehts?');
          expect(viewModel.transcript.length, 3);
        });
      });
    });
  });
}
