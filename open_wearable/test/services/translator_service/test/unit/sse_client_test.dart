import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/sse_client.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/sse_handler.dart';

import 'sse_client_test.mocks.dart';

// Run `flutter pub run build_runner build` to generate mocks.
@GenerateMocks([SSEHandler, http.Client])
void main() {
  late MockSSEHandler mockHandler;
  late MockClient mockHttpClient;

  const testUrl = 'https://example.com';
  const testToken = 'test-token-123';
  const testSessionId = 'session-abc';

  /// Helper that builds a fake [http.StreamedResponse] whose body is the
  /// lines emitted by [controller].
  http.StreamedResponse fakeStreamedResponse(
      StreamController<List<int>> controller, {
        int statusCode = 200,
      }) {
    return http.StreamedResponse(controller.stream, statusCode);
  }

  /// Encodes a plain string as UTF-8 bytes, simulating a network chunk.
  List<int> bytes(String s) => utf8.encode(s);

  setUp(() {
    mockHandler = MockSSEHandler();
    mockHttpClient = MockClient();
  });

  // ---------------------------------------------------------------------------
  // Helper to create an SSEClient that uses the mock http.Client.
  // ---------------------------------------------------------------------------
  // Because SSEClient creates its own http.Client internally we patch the
  // factory via a thin subclass / injection seam used only in tests.
  //
  // NOTE: If your production code doesn't expose a client-factory parameter
  // you should add one (e.g. `http.Client Function()? clientFactory`) so tests
  // can inject a mock. The tests below assume such a parameter was added:
  //
  //   SSEClient({
  //     required this.url,
  //     this.localhost = false,
  //     required SSEHandler eventHandler,
  //     http.Client Function()? clientFactory,   // <-- added for testability
  //   })
  //
  // If you prefer not to change the production class, consider using a
  // package such as `http_mock_adapter` or wrapping http.Client in a thin
  // injectable abstraction.

  SSEClient buildClient() => SSEClient(
    url: testUrl,
    eventHandler: mockHandler,
    clientFactory: () => mockHttpClient, // injected mock
  );

  // ---------------------------------------------------------------------------
  // disconnect()
  // ---------------------------------------------------------------------------
  group('disconnect()', () {
    test('calls onSSEConnectionClosed on the handler', () {
      final client = buildClient();
      client.disconnect();

      verify(mockHandler.onSSEConnectionClosed()).called(1);
    });

    test('clears internal state so a subsequent connect does nothing', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero); // let _connect run

      client.disconnect();

      // After disconnect the stream closing should NOT trigger reconnect;
      // onSSEConnectionClosed is called exactly once (from disconnect itself).
      controller.close();
      await Future.delayed(const Duration(milliseconds: 50));

      verify(mockHandler.onSSEConnectionClosed()).called(1);
      verifyNever(mockHandler.onSSEConnectionOpened());
    });
  });

  // ---------------------------------------------------------------------------
  // initSse() / _connect()
  // ---------------------------------------------------------------------------
  group('initSse() / _connect()', () {
    test('sends GET request with correct URL and headers', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      final captured =
      verify(mockHttpClient.send(captureAny)).captured.single as http.Request;

      expect(captured.method, 'GET');
      expect(
        captured.url.toString(),
        '$testUrl/webapi/stream?channel=$testSessionId',
      );
      expect(captured.headers['Cookie'], '_forward_auth=$testToken');
      expect(captured.headers['Accept'], 'text/event-stream');
      expect(captured.headers['Cache-Control'], 'no-cache');
      expect(captured.headers['Connection'], 'keep-alive');

      client.disconnect();
      await controller.close();
    });

    test('calls onSSEConnectionOpened when server returns 200', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      verify(mockHandler.onSSEConnectionOpened()).called(1);

      client.disconnect();
      await controller.close();
    });

    test('does NOT call onSSEConnectionOpened on non-200 status', () async {
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(
          StreamController<List<int>>(),
          statusCode: 401,
        ),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      verifyNever(mockHandler.onSSEConnectionOpened());
      client.disconnect();
    });

    test('schedules reconnect after non-200 response while still active',
            () async {
          int connectCount = 0;
          final controllers = <StreamController<List<int>>>[];

          when(mockHttpClient.send(any)).thenAnswer((_) async {
            connectCount++;
            final c = StreamController<List<int>>();
            controllers.add(c);
            return fakeStreamedResponse(c, statusCode: connectCount == 1 ? 503 : 200);
          });

          final client = buildClient();
          client.initSse(token: testToken, sessionId: testSessionId);

          // Wait long enough for the 2-second retry to fire.
          await Future.delayed(const Duration(seconds: 3));

          expect(connectCount, greaterThanOrEqualTo(2));

          client.disconnect();
          for (final c in controllers) {
            await c.close();
          }
        });

    test('calls onSSEError and schedules reconnect on send() exception', () async {
      int connectCount = 0;
      when(mockHttpClient.send(any)).thenAnswer((_) async {
        connectCount++;
        if (connectCount == 1) throw Exception('Network failure');
        return fakeStreamedResponse(StreamController<List<int>>());
      });

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(const Duration(seconds: 3));

      verify(mockHandler.onSSEError(any)).called(greaterThanOrEqualTo(1));
      expect(connectCount, greaterThanOrEqualTo(2));

      client.disconnect();
    });
  });

  // ---------------------------------------------------------------------------
  // _handleLine() — event parsing
  // ---------------------------------------------------------------------------
  group('_handleLine() event parsing', () {
    Future<void> sendLinesAndWait(
        StreamController<List<int>> controller,
        List<String> lines,
        ) async {
      for (final line in lines) {
        controller.add(bytes('$line\n'));
      }
      await Future.delayed(Duration.zero);
    }

    test('dispatches onSSEEventReceived for a well-formed data line', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      await sendLinesAndWait(controller, ['data: {"text":"hello"}']);

      final captured =
          verify(mockHandler.onSSEEventReceived(captureAny, captureAny))
              .captured;

      expect(captured[0], 'data');
      final event = captured[1] as MessageEvent;
      expect(event.data, '{"text":"hello"}');
      expect(event.event, 'message');

      client.disconnect();
      await controller.close();
    });

    test('trims whitespace from data value', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      await sendLinesAndWait(controller, ['data:   spaced value   ']);

      final captured =
          verify(mockHandler.onSSEEventReceived(captureAny, captureAny))
              .captured;
      final event = captured[1] as MessageEvent;
      expect(event.data, 'spaced value');

      client.disconnect();
      await controller.close();
    });

    test('ignores comment lines starting with ":"', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      await sendLinesAndWait(controller, [': this is a keep-alive comment']);

      verifyNever(mockHandler.onSSEEventReceived(any, any));

      client.disconnect();
      await controller.close();
    });

    test('ignores blank / whitespace-only lines', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      await sendLinesAndWait(controller, ['', '   ', '\t']);

      verifyNever(mockHandler.onSSEEventReceived(any, any));

      client.disconnect();
      await controller.close();
    });

    test('ignores data lines with empty payload', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      await sendLinesAndWait(controller, ['data:   ']); // whitespace only after prefix

      verifyNever(mockHandler.onSSEEventReceived(any, any));

      client.disconnect();
      await controller.close();
    });

    test('dispatches multiple events for multiple data lines', () async {
      final controller = StreamController<List<int>>();
      when(mockHttpClient.send(any)).thenAnswer(
            (_) async => fakeStreamedResponse(controller),
      );

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      await sendLinesAndWait(
        controller,
        ['data: first', 'data: second', 'data: third'],
      );

      verify(mockHandler.onSSEEventReceived(any, any)).called(3);

      client.disconnect();
      await controller.close();
    });
  });

  // ---------------------------------------------------------------------------
  // Stream lifecycle callbacks
  // ---------------------------------------------------------------------------
  group('Stream lifecycle callbacks', () {
    test('calls onSSEConnectionClosed and reconnects when stream ends', () async {
      int connectCount = 0;
      final controllers = <StreamController<List<int>>>[];

      when(mockHttpClient.send(any)).thenAnswer((_) async {
        connectCount++;
        final c = StreamController<List<int>>();
        controllers.add(c);
        return fakeStreamedResponse(c);
      });

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      // Close the first stream to simulate server-side disconnect.
      await controllers.first.close();
      await Future.delayed(const Duration(seconds: 2));

      verify(mockHandler.onSSEConnectionClosed()).called(greaterThanOrEqualTo(1));
      expect(connectCount, greaterThanOrEqualTo(2));

      client.disconnect();
      for (final c in controllers) {
        if (!c.isClosed) await c.close();
      }
    });

    test('calls onSSEError and reconnects when stream emits an error', () async {
      int connectCount = 0;
      final controllers = <StreamController<List<int>>>[];

      when(mockHttpClient.send(any)).thenAnswer((_) async {
        connectCount++;
        final c = StreamController<List<int>>();
        controllers.add(c);
        return fakeStreamedResponse(c);
      });

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await Future.delayed(Duration.zero);

      controllers.first.addError(Exception('stream error'));
      await Future.delayed(const Duration(seconds: 3));

      verify(mockHandler.onSSEError(any)).called(greaterThanOrEqualTo(1));
      expect(connectCount, greaterThanOrEqualTo(2));

      client.disconnect();
      for (final c in controllers) {
        if (!c.isClosed) await c.close();
      }
    });
  });
}