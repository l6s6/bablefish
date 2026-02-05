import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/sse_handler.dart';

/// Client for handling Server-Sent Events (SSE) connections.
///
/// Manages the connection to the LT server's SSE endpoint for receiving
/// real-time translation events and TTS audio notifications.
class SSEClient {
  http.Client? _eventSourceSse;

  final String url;
  final bool localhost;
  final SSEHandler _eventHandler;

  StreamSubscription? _subscription;
  String? _token;
  String? _sessionId;
  bool _active = false;

  SSEClient({
    required this.url,
    this.localhost = false,
    required SSEHandler eventHandler,
  }) : _eventHandler = eventHandler;

  /// Initialize and start the SSE connection.
  ///
  /// [token] - Authentication token for the LT server.
  /// [sessionId] - The session ID to listen to.
  void initSse({
    required String token,
    required String sessionId,
  }) {
    _token = token;
    _sessionId = sessionId;
    _active = true;
    _connect();
  }

  void _connect() async {
    if (!_active) {
      debugPrint("SSE: _connect called but not active, skipping");
      return;
    }

    try {
      // Cancel old subscription and close old client before creating new one
      await _subscription?.cancel();
      _subscription = null;
      _eventSourceSse?.close();

      if (!_active) {
        debugPrint("SSE: Became inactive during cleanup, stopping");
        return;
      }

      _eventSourceSse = http.Client();
      final request = http.Request(
        "GET",
        Uri.parse("$url/webapi/stream?channel=$_sessionId"),
      );
      request.headers["Cookie"] = "_forward_auth=$_token";
      request.headers["Accept"] = "text/event-stream";
      request.headers["Cache-Control"] = "no-cache";
      request.headers["Connection"] = "keep-alive";

      debugPrint("SSE: Connecting to session $_sessionId...");

      final response = await _eventSourceSse!.send(request);

      if (!_active) {
        debugPrint("SSE: Became inactive after connection, closing");
        _eventSourceSse?.close();
        return;
      }

      if (response.statusCode != 200) {
        debugPrint(
          "SSE: Connection failed with status ${response.statusCode}",
        );
        if (_active) {
          debugPrint("SSE: Retrying in 2s...");
          Future.delayed(const Duration(seconds: 2), () {
            if (_active) _connect();
          });
        }
        return;
      }

      debugPrint("SSE: Connected with status ${response.statusCode}");

      _eventHandler.onSSEConnectionOpened();

      _subscription = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        _handleLine,
        onDone: () {
          _eventHandler.onSSEConnectionClosed();
          if (_active) {
            debugPrint("SSE: Reconnecting in 1s...");
            Future.delayed(const Duration(seconds: 1), () {
              if (_active) _connect();
            });
          }
        },
        onError: (error) {
          _eventHandler.onSSEError(error);
          if (_active) {
            debugPrint("SSE: Reconnecting in 2s after error...");
            Future.delayed(const Duration(seconds: 2), () {
              if (_active) _connect();
            });
          }
        },
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint("SSE: Connection error: $e");
      _eventHandler.onSSEError(e);
      if (_active) {
        Future.delayed(const Duration(seconds: 2), () {
          if (_active) _connect();
        });
      }
    }
  }

  void _handleLine(String line) {
    if (line.trim().isEmpty) return;

    if (line.startsWith(":")) {
      return;
    }

    if (line.startsWith("data:")) {
      final String data = line.substring(5).trim();

      if (data.isEmpty) {
        return;
      }

      final messageEvent = MessageEvent(
        data: data,
        event: "message",
      );

      _eventHandler.onSSEEventReceived("data", messageEvent);
    }
  }

  /// Disconnects the current SSE connection.
  void disconnect() {
    _active = false;

    _subscription?.cancel();
    _subscription = null;

    _eventSourceSse?.close();
    _eventSourceSse = null;

    _sessionId = null;
    _token = null;

    _eventHandler.onSSEConnectionClosed();

    debugPrint("SSE: Disconnected successfully");
  }
}
