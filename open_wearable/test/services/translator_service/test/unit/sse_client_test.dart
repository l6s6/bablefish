import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/sse_client.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/sse_handler.dart';

import 'sse_client_test.mocks.dart';

@GenerateMocks([SSEHandler])

// ---------------------------------------------------------------------------
// TestSseServer — a minimal real HTTP server that speaks SSE.
// ---------------------------------------------------------------------------
class TestSseServer {
  final HttpServer _server;
  final _requests = <HttpRequest>[];

  TestSseServer._(this._server);

  static Future<TestSseServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    return TestSseServer._(server);
  }

  int get port => _server.port;
  String get url => 'http://127.0.0.1:$port';

  /// Begins accepting connections. [onConnect] receives the raw [HttpRequest]
  /// so each test can decide what to write / when to close.
  void listen(void Function(HttpRequest req) onConnect) {
    _server.listen((req) {
      _requests.add(req);
      req.response.headers
        ..set('Content-Type', 'text/event-stream')
        ..set('Cache-Control', 'no-cache')
        ..set('Connection', 'keep-alive');
      onConnect(req);
    });
  }

  /// Sends a single SSE data line to [response].
  static void sendData(HttpResponse response, String data) {
    response.write('data: $data\n\n');
  }

  /// Closes the server.
  Future<void> close() => _server.close(force: true);
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------
void main() {
  late MockSSEHandler mockHandler;
  late TestSseServer server;

  const testToken = 'test-token-123';
  const testSessionId = 'session-abc';

  setUp(() async {
    mockHandler = MockSSEHandler();
    server = await TestSseServer.start();
  });

  tearDown(() async {
    await server.close();
  });

  SSEClient buildClient() => SSEClient(
    url: server.url,
    eventHandler: mockHandler,
  );

  // ---------------------------------------------------------------------------
  // disconnect()
  // ---------------------------------------------------------------------------
  group('disconnect()', () {
    test('calls onSSEConnectionClosed', () {
      final client = buildClient();
      client.disconnect();
      verify(mockHandler.onSSEConnectionClosed()).called(1);
    });

    test('does not reconnect after disconnect when stream closes', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      // Disconnect before the stream closes.
      client.disconnect();
      clearInteractions(mockHandler);

      // Now close the server-side stream — should not trigger a reconnect.
      await req.response.close();
      await Future.delayed(const Duration(milliseconds: 200));

      verifyNever(mockHandler.onSSEConnectionOpened());
      verifyNever(mockHandler.onSSEConnectionClosed());
    });
  });

  // ---------------------------------------------------------------------------
  // initSse() / _connect()
  // ---------------------------------------------------------------------------
  group('initSse() / _connect()', () {
    test('sends GET request to the correct endpoint with required headers',
            () async {
          final completer = Completer<HttpRequest>();
          server.listen((req) => completer.complete(req));

          final client = buildClient();
          client.initSse(token: testToken, sessionId: testSessionId);

          final req = await completer.future;

          expect(req.method, 'GET');
          expect(req.uri.path, '/webapi/stream');
          expect(req.uri.queryParameters['channel'], testSessionId);
          expect(req.headers.value('Accept'), 'text/event-stream');
          expect(req.headers.value('Cache-Control'), 'no-cache');
          expect(req.headers.value('Cookie'), '_forward_auth=$testToken');

          client.disconnect();
          await req.response.close();
        });

    test('calls onSSEConnectionOpened when server returns 200', () async {
      final completer = Completer<void>();
      server.listen((_) => completer.complete());

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      verify(mockHandler.onSSEConnectionOpened()).called(1);
      client.disconnect();
    });

    test('calls onSSEConnectionOpened only once per connection', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);
      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      verify(mockHandler.onSSEConnectionOpened()).called(1);
      client.disconnect();
      await req.response.close();
    });

    test('reconnects automatically when the stream ends', () async {
      int connectionCount = 0;
      server.listen((req) async {
        connectionCount++;
        // Close immediately to force a reconnect.
        await req.response.close();
      });

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      // Wait long enough for at least one reconnect (retry delay is 1s).
      await Future.delayed(const Duration(seconds: 3));

      expect(connectionCount, greaterThanOrEqualTo(2));
      client.disconnect();
    });

    test('calls onSSEConnectionClosed when stream ends', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await req.response.close(); // server closes the stream

      await Future.delayed(const Duration(milliseconds: 200));

      verify(mockHandler.onSSEConnectionClosed()).called(greaterThanOrEqualTo(1));
      client.disconnect();
    });
  });

  // ---------------------------------------------------------------------------
  // _handleLine() — SSE parsing
  // ---------------------------------------------------------------------------
  group('_handleLine() event parsing', () {
    test('dispatches onSSEEventReceived with correct type and data', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      TestSseServer.sendData(req.response, '{"text":"hello"}');
      await Future.delayed(const Duration(milliseconds: 100));

      final captured =
          verify(mockHandler.onSSEEventReceived(captureAny, captureAny)).captured;
      expect(captured[0], 'data');
      final event = captured[1] as MessageEvent;
      expect(event.data, '{"text":"hello"}');
      expect(event.event, 'message');

      client.disconnect();
      await req.response.close();
    });

    test('trims whitespace from the data payload', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      req.response.write('data:   spaced value   \n\n');
      await Future.delayed(const Duration(milliseconds: 100));

      final captured =
          verify(mockHandler.onSSEEventReceived(captureAny, captureAny)).captured;
      expect((captured[1] as MessageEvent).data, 'spaced value');

      client.disconnect();
      await req.response.close();
    });

    test('ignores comment lines starting with ":"', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      req.response.write(': keep-alive\n\n');
      await Future.delayed(const Duration(milliseconds: 100));

      verifyNever(mockHandler.onSSEEventReceived(any, any));

      client.disconnect();
      await req.response.close();
    });

    test('ignores blank and whitespace-only lines', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      req.response.write('\n   \n\t\n');
      await Future.delayed(const Duration(milliseconds: 100));

      verifyNever(mockHandler.onSSEEventReceived(any, any));

      client.disconnect();
      await req.response.close();
    });

    test('ignores data lines with an empty payload', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      req.response.write('data:   \n\n');
      await Future.delayed(const Duration(milliseconds: 100));

      verifyNever(mockHandler.onSSEEventReceived(any, any));

      client.disconnect();
      await req.response.close();
    });

    test('dispatches one event per data line for multiple lines', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      TestSseServer.sendData(req.response, 'first');
      TestSseServer.sendData(req.response, 'second');
      TestSseServer.sendData(req.response, 'third');
      await Future.delayed(const Duration(milliseconds: 100));

      verify(mockHandler.onSSEEventReceived(any, any)).called(3);

      client.disconnect();
      await req.response.close();
    });

    test('handles multiple events arriving in a single chunk', () async {
      final completer = Completer<HttpRequest>();
      server.listen((req) => completer.complete(req));

      final client = buildClient();
      client.initSse(token: testToken, sessionId: testSessionId);

      final req = await completer.future;
      await Future.delayed(const Duration(milliseconds: 50));

      // Send all at once as one TCP chunk.
      req.response.write('data: a\n\ndata: b\n\ndata: c\n\n');
      await Future.delayed(const Duration(milliseconds: 100));

      verify(mockHandler.onSSEEventReceived(any, any)).called(3);

      client.disconnect();
      await req.response.close();
    });
  });
}