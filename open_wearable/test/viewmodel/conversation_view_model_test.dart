import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/translator_view_model.dart';

/// Mock class for the Translator Viewmodel
class MockTranslatorViewModel extends Mock implements TranslatorViewModel {}

/// Mock class for the Recording Viewmodel
class MockRecordingViewModel extends Mock implements RecordingViewModel {}

/// Tests for the [ConversationViewModel] class.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('conversation viewmodel', () {
    late ConversationViewModel conversationViewModel;
    late MockTranslatorViewModel mockTranslatorViewModel;
    late MockRecordingViewModel mockRecordingViewModel;

    final testUser = const User(
      userId: 'user-123',
      username: 'TestUser',
      ltToken: 'testToken',
      language: Languages.english,
      allowRecording: true,
      ttsVolume: 80,
    );
    final fakeUser = User(
      userId: 'fake',
      username: 'fake',
      ltToken: '',
      language: Languages.english,
      ttsVolume: 80,
      allowRecording: false,
    );

    final testGuest = const User(
      userId: 'guest-123',
      username: 'GuestUser',
      ltToken: 'guestToken',
      language: Languages.german,
      allowRecording: true,
      ttsVolume: 80,
    );

    final testGuestNoRecording = const User(
      userId: 'guest-456',
      username: 'GuestNoRec',
      ltToken: 'guestToken2',
      language: Languages.german,
      allowRecording: false,
      ttsVolume: 80,
    );

    final testRoom = RoomData(
      roomCode: RoomCodes.heidelberg,
      host: testUser,
      guest: testGuest,
      status: RoomStatus.waiting,
    );

    /// Room where the guest does not allow recording
    final testRoomGuestNoRecording = RoomData(
      roomCode: RoomCodes.heidelberg,
      host: testUser,
      guest: testGuestNoRecording,
      status: RoomStatus.waiting,
    );

    /// Room where the host does not allow recording
    final testRoomHostNoRecording = RoomData(
      roomCode: RoomCodes.heidelberg,
      host: fakeUser,
      guest: testGuest,
      status: RoomStatus.waiting,
    );

    final fakeRoom = RoomData(
      roomCode: RoomCodes.heidelberg,
      host: fakeUser,
      status: RoomStatus.waiting,
    );

    setUpAll(() {
      registerFallbackValue(fakeUser);
      registerFallbackValue(fakeRoom);
      registerFallbackValue(
        Recording(
          id: '1',
          title: '',
          partnerName: '',
          startTime: DateTime.now(),
          endTime: DateTime.now(),
          isFavourite: false,
          transcript: '',
          audioFilePath: '',
        ),
      );
    });

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/permissions/methods'),
        (methodCall) async {
          if (methodCall.method == 'checkPermissionStatus') return 1; // granted
          return null;
        },
      );

      mockTranslatorViewModel = MockTranslatorViewModel();
      mockRecordingViewModel = MockRecordingViewModel();

      when(() => mockTranslatorViewModel.dispose()).thenReturn(null);
      when(() => mockTranslatorViewModel.transcript).thenReturn([]);
      when(() => mockTranslatorViewModel.status)
          .thenReturn(TranslatorStatus.ready);
      when(() => mockTranslatorViewModel.isPartnerSpeaking).thenReturn(false);

      conversationViewModel = ConversationViewModel(
        translatorViewModel: mockTranslatorViewModel,
        recordingViewModel: mockRecordingViewModel,
      );
    });

    /// Tests for the constructor and getter methods.
    group('initialization and getters', () {
      test('Initial values correct', () {
        expect(conversationViewModel.isConnected, isFalse);
        expect(conversationViewModel.isTranslationActive, isFalse);
        expect(conversationViewModel.hasTranslationError, isFalse);
        expect(conversationViewModel.transcript, isEmpty);
      });

      test('should notify listeners and update state via translator callbacks',
          () {
        bool notified = false;
        conversationViewModel.addListener(() => notified = true);

        final onTranscriptUpdated = verify(
          () => mockTranslatorViewModel.onTranscriptUpdated = captureAny(),
        ).captured.first as Function(String);
        onTranscriptUpdated('Test Text');
        expect(notified, isTrue);
        notified = false;

        final onStatusChanged =
            verify(() => mockTranslatorViewModel.onStatusChanged = captureAny())
                .captured
                .first as Function(TranslatorStatus);
        onStatusChanged(TranslatorStatus.translating);
        expect(notified, isTrue);
        notified = false;

        final onPartnerSpeaking = verify(
          () => mockTranslatorViewModel.onPartnerSpeakingChanged = captureAny(),
        ).captured.first as Function(bool);
        onPartnerSpeaking(true);
        expect(notified, isTrue);
      });

      test('setConnected should change status and notify listener', () {
        bool notified = false;
        conversationViewModel.addListener(() => notified = true);

        conversationViewModel.setConnected(true);

        expect(conversationViewModel.isConnected, isTrue);
        expect(notified, isTrue);
      });
    });

    /// Tests for startConversation method
    group('startConversation', () {
      test('should initialize session when successful', () async {
        const expectedSessionId = 'session-id';

        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => expectedSessionId);

        final result = await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'PartnerA',
        );

        expect(result, expectedSessionId);
        expect(conversationViewModel.mySessionId, expectedSessionId);
        expect(conversationViewModel.isTranslationActive, isTrue);
        verify(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: testUser,
            roomData: testRoom,
            isHost: true,
          ),
        ).called(1);
      });

      test(
          'should set translation error to true when failing in initialization',
          () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenThrow(Exception('LT Error'));

        final result = await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'PartnerA',
        );

        expect(result, isNull);
        expect(conversationViewModel.hasTranslationError, isTrue);
      });

      test('should call onSessionIdCreated when session is initialized',
          () async {
        String? capturedId;
        conversationViewModel.onSessionIdCreated = (id) => capturedId = id;

        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'new-session-123');

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'PartnerA',
        );

        expect(capturedId, 'new-session-123');
      });
    });

    /// Tests for startListeningToPartner method
    group('startListeningToPartner', () {
      test('should start translation and recording', () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'my-id');

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'PartnerA',
        );

        when(() => mockTranslatorViewModel.startTranslation(any(), any()))
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.startConversationRecording())
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.isTranslating).thenReturn(false);

        await conversationViewModel.startListeningToPartner(
          'partner-id',
          'token',
        );

        verify(
          () => mockTranslatorViewModel.startTranslation('partner-id', 'token'),
        ).called(1);
        verify(() => mockTranslatorViewModel.startConversationRecording())
            .called(1);
      });

      test('should NOT start when partnerId is equal to ownId', () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'same-id');

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'PartnerA',
        );

        await conversationViewModel.startListeningToPartner('same-id', 'token');

        verifyNever(
          () => mockTranslatorViewModel.startTranslation(any(), any()),
        );
      });

      test('should return early if mySessionId is null', () async {
        await conversationViewModel.startListeningToPartner(
          'partner-id',
          'token',
        );
        verifyNever(
          () => mockTranslatorViewModel.startTranslation(any(), any()),
        );
      });

      test('should return early if already translating', () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'my-id');

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'P1',
        );

        when(() => mockTranslatorViewModel.isTranslating).thenReturn(true);

        await conversationViewModel.startListeningToPartner(
          'partner-id',
          'token',
        );

        verifyNever(
          () => mockTranslatorViewModel.startTranslation('partner-id', 'token'),
        );
      });
    });

    /// Tests for stopConversation method
    group('stopConversation', () {
      test('should stop translation and save recording', () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'my-id');

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'PartnerA',
        );

        when(() => mockTranslatorViewModel.stopTranslation())
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.stopConversationRecording())
            .thenAnswer((_) async => 'path/to/audio.m4a');
        when(() => mockRecordingViewModel.addRecording(any()))
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.transcript)
            .thenReturn(['Hello', 'World']);

        await conversationViewModel.stopConversation();

        expect(conversationViewModel.isTranslationActive, isFalse);
        expect(conversationViewModel.mySessionId, isNull);
        verify(() => mockTranslatorViewModel.stopTranslation()).called(1);
        verify(() => mockRecordingViewModel.addRecording(any())).called(1);
      });
    });

    /// Tests for the Transcript
    group('Transcript Management', () {
      test('clearTranscript should call TranslatorViewModel', () {
        conversationViewModel.clearTranscript();
        verify(() => mockTranslatorViewModel.clearTranscript()).called(1);
      });

      test('getFullTranscript should put list together correctly', () {
        when(() => mockTranslatorViewModel.transcript)
            .thenReturn(['column 1', 'column 2']);
        final result = conversationViewModel.getFullTranscript();
        expect(result, 'column 1\ncolumn 2');
      });
    });

    /// Tests for recording consent logic
    group('Recording consent', () {
      test('should start recording when both users allow recording', () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'my-id');
        when(() => mockTranslatorViewModel.startTranslation(any(), any()))
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.startConversationRecording())
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.isTranslating).thenReturn(false);

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'GuestUser',
        );

        await conversationViewModel.startListeningToPartner(
          'partner-id',
          'token',
        );

        verify(() => mockTranslatorViewModel.startConversationRecording())
            .called(1);
      });

      test('should NOT start recording when guest disallows recording',
          () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'my-id');
        when(() => mockTranslatorViewModel.startTranslation(any(), any()))
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.isTranslating).thenReturn(false);

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoomGuestNoRecording,
          isHost: true,
          partnerName: 'GuestNoRec',
        );

        await conversationViewModel.startListeningToPartner(
          'partner-id',
          'token',
        );

        verifyNever(() => mockTranslatorViewModel.startConversationRecording());
      });

      test('should NOT start recording when host disallows recording',
          () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'my-id');
        when(() => mockTranslatorViewModel.startTranslation(any(), any()))
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.isTranslating).thenReturn(false);

        await conversationViewModel.startConversation(
          currentUser: fakeUser, // fakeUser has allowRecording=false
          roomData: testRoomHostNoRecording,
          isHost: true,
          partnerName: 'GuestUser',
        );

        await conversationViewModel.startListeningToPartner(
          'partner-id',
          'token',
        );

        verifyNever(() => mockTranslatorViewModel.startConversationRecording());
      });

      test('should NOT save recording on stop when guest disallows recording',
          () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'my-id');
        when(() => mockTranslatorViewModel.stopTranslation())
            .thenAnswer((_) async => {});

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoomGuestNoRecording,
          isHost: true,
          partnerName: 'GuestNoRec',
        );

        await conversationViewModel.stopConversation();

        verifyNever(() => mockRecordingViewModel.addRecording(any()));
        verifyNever(() => mockTranslatorViewModel.stopConversationRecording());
      });

      test('should save recording on stop when both users allow recording',
          () async {
        when(
          () => mockTranslatorViewModel.initializeTranslation(
            currentUser: any(named: 'currentUser'),
            roomData: any(named: 'roomData'),
            isHost: any(named: 'isHost'),
          ),
        ).thenAnswer((_) async => 'my-id');
        when(() => mockTranslatorViewModel.startTranslation(any(), any()))
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.startConversationRecording())
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.isTranslating).thenReturn(false);
        when(() => mockTranslatorViewModel.stopTranslation())
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.stopConversationRecording())
            .thenAnswer((_) async => 'path/to/audio.m4a');
        when(() => mockRecordingViewModel.addRecording(any()))
            .thenAnswer((_) async => {});
        when(() => mockTranslatorViewModel.transcript)
            .thenReturn(['Hello', 'World']);

        await conversationViewModel.startConversation(
          currentUser: testUser,
          roomData: testRoom,
          isHost: true,
          partnerName: 'GuestUser',
        );

        await conversationViewModel.startListeningToPartner(
          'partner-id',
          'token',
        );
        await conversationViewModel.stopConversation();

        verify(() => mockRecordingViewModel.addRecording(any())).called(1);
      });
    });

    group('Dispose', () {
      test('dispose should dispose translatorViewModel', () {
        conversationViewModel.dispose();
        verify(() => mockTranslatorViewModel.dispose()).called(1);
      });
    });

    /// Tests for mute functionality
    group('Mute toggle', () {
      test('should initially not be muted', () {
        expect(conversationViewModel.isMuted, isFalse);
      });

      test('toggleMute should mute and call pauseAudio', () {
        conversationViewModel.toggleMute();

        expect(conversationViewModel.isMuted, isTrue);
        verify(() => mockTranslatorViewModel.pauseAudio()).called(1);
      });

      test('toggleMute twice should unmute and call unpauseAudio', () {
        conversationViewModel.toggleMute(); // mute
        conversationViewModel.toggleMute(); // unmute

        expect(conversationViewModel.isMuted, isFalse);
        verify(() => mockTranslatorViewModel.pauseAudio()).called(1);
        verify(() => mockTranslatorViewModel.unpauseAudio()).called(1);
      });

      test('toggleMute should notify listeners', () {
        bool notified = false;
        conversationViewModel.addListener(() => notified = true);

        conversationViewModel.toggleMute();

        expect(notified, isTrue);
      });
    });
  });
}
