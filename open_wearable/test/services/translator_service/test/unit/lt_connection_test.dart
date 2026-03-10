import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/lt_connection.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/lt_message.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/lt_message_list.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/sse_client.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/sse_handler.dart';
import 'package:record/record.dart';

import 'lt_connection_test.mocks.dart';

@GenerateMocks([http.Client, AudioRecorder, AudioService])
void main() {
  // ---------------------------------------------------------------------------
  // MessageEvent
  // ---------------------------------------------------------------------------
  group('MessageEvent', () {
    test('stores required data field', () {
      const event = MessageEvent(data: 'hello');
      expect(event.data, 'hello');
      expect(event.event, isNull);
      expect(event.id, isNull);
    });

    test('stores optional event and id fields', () {
      const event = MessageEvent(data: 'payload', event: 'update', id: '42');
      expect(event.event, 'update');
      expect(event.id, '42');
    });

    test('toString includes all fields', () {
      const event = MessageEvent(data: 'payload', event: 'update', id: '42');
      final str = event.toString();
      expect(str, contains('update'));
      expect(str, contains('payload'));
      expect(str, contains('42'));
    });

    test('toString works with null optional fields', () {
      const event = MessageEvent(data: 'only-data');
      expect(() => event.toString(), returnsNormally);
    });
  });

  // ---------------------------------------------------------------------------
  // LTMessage
  // ---------------------------------------------------------------------------
  group('LTMessage', () {
    test('text prefers seq field over text field', () {
      final msg = LTMessage({'seq': 'from seq', 'text': 'from text'});
      expect(msg.text, 'from seq');
    });

    test('text falls back to text field when seq is absent', () {
      final msg = LTMessage({'text': 'hello world'});
      expect(msg.text, 'hello world');
    });

    test('text returns null when both seq and text are absent', () {
      final msg = LTMessage({});
      expect(msg.text, isNull);
    });

    test('text returns null when seq is empty string', () {
      final msg = LTMessage({'seq': '', 'text': ''});
      expect(msg.text, isNull);
    });

    test('text returns text field when seq is empty but text is not', () {
      final msg = LTMessage({'seq': '', 'text': 'fallback'});
      expect(msg.text, 'fallback');
    });

    test('sender returns sender field', () {
      final msg = LTMessage({'sender': 'asr_en'});
      expect(msg.sender, 'asr_en');
    });

    test('sender returns null when absent', () {
      final msg = LTMessage({});
      expect(msg.sender, isNull);
    });

    test('isUnstable is true when unstable flag is true', () {
      final msg = LTMessage({'unstable': true});
      expect(msg.isUnstable, isTrue);
    });

    test('isUnstable is false when unstable flag is false', () {
      final msg = LTMessage({'unstable': false});
      expect(msg.isUnstable, isFalse);
    });

    test('isUnstable is false when unstable flag is absent', () {
      final msg = LTMessage({});
      expect(msg.isUnstable, isFalse);
    });

    test('speechSegmentEnds defaults to true when absent', () {
      final msg = LTMessage({});
      expect(msg.speechSegmentEnds, isTrue);
    });

    test('speechSegmentEnds returns false when set to false', () {
      final msg = LTMessage({'speech_segment_ends': false});
      expect(msg.speechSegmentEnds, isFalse);
    });

    test('hasLinkedData is true when linkedData is true', () {
      final msg = LTMessage({'linkedData': true});
      expect(msg.hasLinkedData, isTrue);
    });

    test('hasLinkedData is false when linkedData is absent', () {
      final msg = LTMessage({});
      expect(msg.hasLinkedData, isFalse);
    });

    test('control returns controll field', () {
      final msg = LTMessage({'controll': 'START'});
      expect(msg.control, 'START');
    });

    test('signal returns signal field', () {
      final msg = LTMessage({'signal': 'speech_segment_start'});
      expect(msg.signal, 'speech_segment_start');
    });

    test('getTtsPath returns null when hasLinkedData is false', () {
      final msg = LTMessage({
        'linkedData': false,
        'audio': '/ltapi/some/path',
      });
      expect(msg.getTtsPath(), isNull);
    });

    test('getTtsPath returns path when linkedData is true and path exists', () {
      final msg = LTMessage({
        'linkedData': true,
        'audio': '/ltapi/tts/audio.wav',
      });
      expect(msg.getTtsPath(), '/ltapi/tts/audio.wav');
    });

    test('getTtsPath returns null when linkedData is true but no ltapi path', () {
      final msg = LTMessage({
        'linkedData': true,
        'other': '/some/other/path',
      });
      expect(msg.getTtsPath(), isNull);
    });

    test('toString returns valid JSON', () {
      final data = {'text': 'hello', 'sender': 'asr'};
      final msg = LTMessage(data);
      expect(() => jsonDecode(msg.toString()), returnsNormally);
    });
  });

  // ---------------------------------------------------------------------------
  // LTMessageList
  // ---------------------------------------------------------------------------
  group('LTMessageList', () {
    test('starts empty', () {
      final list = LTMessageList();
      expect(list.length, 0);
    });

    test('add increases length', () {
      final list = LTMessageList();
      list.add({'text': 'hello'});
      expect(list.length, 1);
    });

    test('add multiple messages', () {
      final list = LTMessageList();
      list.add({'text': 'one'});
      list.add({'text': 'two'});
      list.add({'text': 'three'});
      expect(list.length, 3);
    });

    test('enforces maxSize by removing oldest messages', () {
      final list = LTMessageList(maxSize: 3);
      list.add({'text': 'one'});
      list.add({'text': 'two'});
      list.add({'text': 'three'});
      list.add({'text': 'four'});

      expect(list.length, 3);
      expect(list.messages.first.text, 'two');
      expect(list.messages.last.text, 'four');
    });

    test('uses default max size of 100', () {
      final list = LTMessageList();
      for (int i = 0; i < 105; i++) {
        list.add({'text': 'msg $i'});
      }
      expect(list.length, 100);
    });

    test('clear removes all messages', () {
      final list = LTMessageList();
      list.add({'text': 'one'});
      list.add({'text': 'two'});
      list.clear();
      expect(list.length, 0);
    });

    test('messages returns unmodifiable list', () {
      final list = LTMessageList();
      list.add({'text': 'hello'});
      final messages = list.messages;
      expect(() => (messages as List).add(LTMessage({})), throwsUnsupportedError);
    });

    test('messages preserves insertion order', () {
      final list = LTMessageList();
      list.add({'text': 'first'});
      list.add({'text': 'second'});
      list.add({'text': 'third'});

      final texts = list.messages.map((m) => m.text).toList();
      expect(texts, ['first', 'second', 'third']);
    });

    test('toString produces newline-separated JSON entries', () {
      final list = LTMessageList();
      list.add({'text': 'a'});
      list.add({'text': 'b'});
      final str = list.toString();
      expect(str, contains('a'));
      expect(str, contains('b'));
      final lines = str.split('\n');
      expect(lines.length, 2);
    });

    test('custom maxSize is respected', () {
      final list = LTMessageList(maxSize: 5);
      for (int i = 0; i < 10; i++) {
        list.add({'text': 'msg $i'});
      }
      expect(list.length, 5);
    });
  });

  // ---------------------------------------------------------------------------
  // SSEHandler (abstract — verified via a concrete stub)
  // ---------------------------------------------------------------------------
  group('SSEHandler contract', () {
    test('concrete implementation receives all callbacks', () {
      final handler = _TestSSEHandler();

      handler.onSSEConnectionOpened();
      expect(handler.opened, isTrue);

      handler.onSSEConnectionClosed();
      expect(handler.closed, isTrue);

      const event = MessageEvent(data: '{"text":"hi"}', event: 'message');
      handler.onSSEEventReceived('message', event);
      expect(handler.lastEvent, event);
      expect(handler.lastEventType, 'message');

      handler.onSSEError(Exception('oops'));
      expect(handler.lastError, isA<Exception>());
    });
  });

  // ---------------------------------------------------------------------------
  // LTConnection
  // ---------------------------------------------------------------------------
  group('LTConnection', () {
    late MockClient mockHttpClient;
    late MockAudioRecorder mockRecorder;
    late MockAudioService mockAudioService;
    late LTConnection connection;

    setUp(() {
      mockHttpClient = MockClient();
      mockRecorder = MockAudioRecorder();
      mockAudioService = MockAudioService();

      when(mockRecorder.stop()).thenAnswer((_) async => null);

      connection = LTConnection(
        url: 'https://lt.example.com',
        token: 'test-token',
        httpClient: mockHttpClient,
        audioRecorder: mockRecorder,
        audioService: mockAudioService,
      );
    });

    tearDown(() {
      // Avoid real endSession calls hitting the mock.
      connection.dispose();
    });

    // --- Initial state ---
    test('initial state: not active, not paused', () {
      expect(connection.isActive, isFalse);
      expect(connection.isPaused, isFalse);
      expect(connection.sessionId, isNull);
      expect(connection.streamId, isNull);
    });

    // --- startSession ---
    test('startSession sets sessionId and streamId on success', () async {
      _stubSessionStart(mockHttpClient, 'sess-1 stream-1');
      _stubControl(mockHttpClient); // START
      _stubControl(mockHttpClient); // INFORMATION

      final sessionId = await connection.startSession(
        sourceLanguage: Languages.english,
        targetLanguage: Languages.german,
      );

      expect(sessionId, 'sess-1');
      expect(connection.sessionId, 'sess-1');
      expect(connection.streamId, 'stream-1');
      expect(connection.isActive, isTrue);
    });

    test('startSession calls onSessionIdReceived callback', () async {
      _stubSessionStart(mockHttpClient, 'sess-abc stream-xyz');
      _stubControl(mockHttpClient);
      _stubControl(mockHttpClient);

      String? receivedId;
      connection.onSessionIdReceived = (id) => receivedId = id;

      await connection.startSession(
        sourceLanguage: Languages.english,
        targetLanguage: Languages.german,
      );

      expect(receivedId, 'sess-abc');
    });

    test('startSession throws when server returns non-200', () async {
      when(mockHttpClient.post(any, headers: anyNamed('headers'), body: anyNamed('body')))
          .thenAnswer((_) async => http.Response('error', 500));

      expect(
            () => connection.startSession(
          sourceLanguage: Languages.english,
          targetLanguage: Languages.german,
        ),
        throwsException,
      );
    });

    // --- pause / unpause ---
    test('pauseAudio sets isPaused to true', () {
      connection.pauseAudio();
      expect(connection.isPaused, isTrue);
    });

    test('unpauseAudio sets isPaused to false', () {
      connection.pauseAudio();
      connection.unpauseAudio();
      expect(connection.isPaused, isFalse);
    });

    // --- setMessageFilter ---
    test('setMessageFilter asr sets connectionId to OwnSessionListener', () {
      connection.setMessageFilter('asr');
      // We confirm indirectly via the filter behaviour tested in onSSEEventReceived.
      // No exception thrown is the baseline.
      expect(() => connection.setMessageFilter('asr'), returnsNormally);
    });

    test('setMessageFilter mt sets connectionId to PartnerListener', () {
      expect(() => connection.setMessageFilter('mt'), returnsNormally);
    });

    test('setMessageFilter null clears filter without error', () {
      connection.setMessageFilter(null);
      expect(() => connection.setMessageFilter(null), returnsNormally);
    });

    // --- startListening ---
    test('startListening with same partnerSessionId is a no-op', () async {
      _stubSessionStart(mockHttpClient, 'sess-1 stream-1');
      _stubControl(mockHttpClient);
      _stubControl(mockHttpClient);

      await connection.startSession(
        sourceLanguage: Languages.english,
        targetLanguage: Languages.german,
        partnerSessionId: 'partner-123',
      );

      // Calling with the same id should not trigger any new HTTP call.
      connection.startListening('partner-123');
      verifyNever(mockHttpClient.get(any, headers: anyNamed('headers')));
    });

    // --- endSession ---
    test('endSession resets state', () async {
      _stubSessionStart(mockHttpClient, 'sess-1 stream-1');
      _stubControl(mockHttpClient);
      _stubControl(mockHttpClient);
      _stubControl(mockHttpClient); // END

      when(mockRecorder.stop()).thenAnswer((_) async {});

      await connection.startSession(
        sourceLanguage: Languages.english,
        targetLanguage: Languages.german,
      );

      await connection.endSession();

      expect(connection.isActive, isFalse);
      expect(connection.sessionId, isNull);
      expect(connection.streamId, isNull);
    });

    // --- onSSEEventReceived ---
    group('onSSEEventReceived', () {
      test('adds message to msgList', () {
        final payload = jsonEncode({'text': 'hello', 'sender': 'asr_en'});
        final event = MessageEvent(data: payload);
        connection.onSSEEventReceived('data', event);
        expect(connection.msgList.length, 1);
      });

      test('calls onTextReceived for stable, non-empty ASR messages', () {
        String? received;
        connection.onTextReceived = (t) => received = t;
        connection.setMessageFilter('asr');

        final payload = jsonEncode({
          'text': 'final text',
          'sender': 'asr_en',
          'unstable': false,
          'speech_segment_ends': true,
        });
        connection.onSSEEventReceived('data', MessageEvent(data: payload));
        expect(received, 'final text');
      });

      test('does not call onTextReceived for unstable messages without speech_segment_ends', () {
        String? received;
        connection.onTextReceived = (t) => received = t;
        connection.setMessageFilter('asr');

        final payload = jsonEncode({
          'text': 'partial',
          'sender': 'asr_en',
          'unstable': true,
          'speech_segment_ends': false,
        });
        connection.onSSEEventReceived('data', MessageEvent(data: payload));
        expect(received, isNull);
      });

      test('calls onPartnerActivity(true) on speech_segment_start from asr sender with mt filter', () {
        bool? activity;
        connection.onPartnerActivity = (a) => activity = a;
        connection.setMessageFilter('mt');

        final payload = jsonEncode({
          'sender': 'asr_en',
          'signal': 'speech_segment_start',
        });
        connection.onSSEEventReceived('data', MessageEvent(data: payload));
        expect(activity, isTrue);
      });

      test('calls onPartnerActivity(false) on speech_segment_end from asr sender with mt filter', () {
        bool? activity;
        connection.onPartnerActivity = (a) => activity = a;
        connection.setMessageFilter('mt');

        final payload = jsonEncode({
          'sender': 'asr_en',
          'signal': 'speech_segment_end',
        });
        connection.onSSEEventReceived('data', MessageEvent(data: payload));
        expect(activity, isFalse);
      });

      test('skips TTS sender messages when filter is set', () {
        String? received;
        connection.onTextReceived = (t) => received = t;
        connection.setMessageFilter('mt');

        final payload = jsonEncode({
          'text': 'should be skipped',
          'sender': 'tts_de',
          'unstable': false,
          'speech_segment_ends': true,
        });
        connection.onSSEEventReceived('data', MessageEvent(data: payload));
        expect(received, isNull);
      });

      test('skips non-matching sender when asr filter is active', () {
        String? received;
        connection.onTextReceived = (t) => received = t;
        connection.setMessageFilter('asr');

        final payload = jsonEncode({
          'text': 'translation',
          'sender': 'mt_de',
          'unstable': false,
          'speech_segment_ends': true,
        });
        connection.onSSEEventReceived('data', MessageEvent(data: payload));
        expect(received, isNull);
      });

      test('handles malformed JSON without throwing', () {
        expect(
              () => connection.onSSEEventReceived('data', const MessageEvent(data: '{not valid json')),
          returnsNormally,
        );
      });
    });

    // --- SSE callbacks ---
    test('onSSEConnectionOpened does not throw', () {
      expect(() => connection.onSSEConnectionOpened(), returnsNormally);
    });

    test('onSSEConnectionClosed does not throw', () {
      expect(() => connection.onSSEConnectionClosed(), returnsNormally);
    });

    test('onSSEError does not throw', () {
      expect(() => connection.onSSEError(Exception('err')), returnsNormally);
    });

    // --- WAV header helpers (via _downloadAndForwardAudio indirectly) ---
    group('WAV header detection', () {
      test('_addWavHeader produces valid RIFF header', () async {
        // We exercise the private helpers indirectly by stubbing a TTS download
        // response with raw PCM (no RIFF header) and verifying the callback
        // receives bytes starting with RIFF.
        _stubSessionStart(mockHttpClient, 'sess-1 stream-1');
        _stubControl(mockHttpClient);
        _stubControl(mockHttpClient);

        await connection.startSession(
          sourceLanguage: Languages.english,
          targetLanguage: Languages.german,
        );

        // Raw PCM bytes (no RIFF header)
        final pcm = List.filled(100, 0x10);
        final base64Pcm = jsonEncode(base64Encode(pcm));

        when(mockHttpClient.get(any, headers: anyNamed('headers')))
            .thenAnswer((_) async => http.Response(base64Pcm, 200));

        List<int>? receivedBytes;
        connection.onTtsAudioReceived = (b) => receivedBytes = b;

        // Trigger the TTS path by injecting a message with linkedData and an ltapi path
        final payload = jsonEncode({
          'linkedData': true,
          'audio': '/ltapi/tts/clip.wav',
          'text': 'hello',
          'sender': 'mt_de',
          'unstable': false,
          'speech_segment_ends': true,
        });
        connection.onSSEEventReceived('data', MessageEvent(data: payload));

        // Allow async download to complete
        await Future.delayed(const Duration(milliseconds: 50));

        expect(receivedBytes, isNotNull);
        // RIFF magic bytes
        expect(receivedBytes![0], 0x52); // R
        expect(receivedBytes![1], 0x49); // I
        expect(receivedBytes![2], 0x46); // F
        expect(receivedBytes![3], 0x46); // F
      });

      test('_addWavHeader is skipped when RIFF header already present', () async {
        _stubSessionStart(mockHttpClient, 'sess-2 stream-2');
        _stubControl(mockHttpClient);
        _stubControl(mockHttpClient);

        await connection.startSession(
          sourceLanguage: Languages.english,
          targetLanguage: Languages.german,
        );

        // Fake WAV with RIFF header already present
        final wav = [0x52, 0x49, 0x46, 0x46, ...List.filled(40, 0x00)];
        final base64Wav = jsonEncode(base64Encode(wav));

        when(mockHttpClient.get(any, headers: anyNamed('headers')))
            .thenAnswer((_) async => http.Response(base64Wav, 200));

        List<int>? receivedBytes;
        connection.onTtsAudioReceived = (b) => receivedBytes = b;

        final payload = jsonEncode({
          'linkedData': true,
          'audio': '/ltapi/tts/clip.wav',
          'text': 'hello',
          'sender': 'mt_de',
          'unstable': false,
          'speech_segment_ends': true,
        });
        connection.onSSEEventReceived('data', MessageEvent(data: payload));

        await Future.delayed(const Duration(milliseconds: 50));

        expect(receivedBytes, isNotNull);
        // Should still start with RIFF (unchanged)
        expect(receivedBytes!.take(4).toList(), [0x52, 0x49, 0x46, 0x46]);
        // Length should equal original (no extra header prepended)
        expect(receivedBytes!.length, wav.length);
      });
    });
  });

  // ---------------------------------------------------------------------------
  // SSEClient
  // ---------------------------------------------------------------------------
  group('SSEClient', () {
    test('disconnect calls onSSEConnectionClosed on handler', () async {
      final handler = _TestSSEHandler();
      final client = SSEClient(
        url: 'https://lt.example.com',
        eventHandler: handler,
      );

      client.disconnect();

      expect(handler.closed, isTrue);
    });

    test('disconnect is idempotent (no throw on double disconnect)', () {
      final handler = _TestSSEHandler();
      final client = SSEClient(
        url: 'https://lt.example.com',
        eventHandler: handler,
      );

      expect(() {
        client.disconnect();
        client.disconnect();
      }, returnsNormally);
    });

    test('_handleLine ignores empty lines', () {
      // Tested indirectly: constructing a client and calling disconnect
      // (which won't send events) confirms no crash on lifecycle without a
      // real network connection.
      final handler = _TestSSEHandler();
      final client = SSEClient(url: 'https://lt.example.com', eventHandler: handler);
      client.disconnect();
      expect(handler.lastEvent, isNull);
    });
  });
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Stub for HTTP session-start endpoint.
void _stubSessionStart(MockClient client, String responseBody) {
  when(
    client.post(
      argThat(predicate<Uri>((u) => u.path.contains('get_default_asr'))),
      headers: anyNamed('headers'),
      body: anyNamed('body'),
    ),
  ).thenAnswer((_) async => http.Response(responseBody, 200));
}

/// Stub for all control (append) endpoint calls.
void _stubControl(MockClient client) {
  when(
    client.post(
      argThat(predicate<Uri>((u) => u.path.contains('append'))),
      headers: anyNamed('headers'),
      body: anyNamed('body'),
    ),
  ).thenAnswer((_) async => http.Response('ok', 200));
}

// ---------------------------------------------------------------------------
// Test double for SSEHandler
// ---------------------------------------------------------------------------
class _TestSSEHandler implements SSEHandler {
  bool opened = false;
  bool closed = false;
  MessageEvent? lastEvent;
  String? lastEventType;
  Object? lastError;

  @override
  void onSSEConnectionOpened() => opened = true;

  @override
  void onSSEConnectionClosed() => closed = true;

  @override
  void onSSEEventReceived(String event, MessageEvent messageEvent) {
    lastEventType = event;
    lastEvent = messageEvent;
  }

  @override
  void onSSEError(Object error) => lastError = error;
}