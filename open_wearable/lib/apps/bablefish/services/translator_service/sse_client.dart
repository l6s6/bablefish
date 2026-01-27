import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'default_event_handler.dart';
import 'event_handler.dart';

/// Client for handling Server-Sent Events (SSE) connections.
///
/// Manages the connection to the LT server's SSE endpoint for receiving
/// real-time translation events and TTS audio notifications.
class SSEClient {
  // ÄNDERUNG: eventSourceSse als http.Client implementiert statt EventSource
  // da Dart/Flutter kein natives EventSource hat
  http.Client? _eventSourceSse;

  final String url;
  final bool localhost;

  StreamSubscription? _subscription;
  EventHandler _eventHandler;
  String? _token;
  String? _sessionId;
  bool _active = false;

  SSEClient({
    required this.url,
    this.localhost = false,
    EventHandler? eventHandler,
  }) : _eventHandler = eventHandler ?? DefaultEventHandler();

  /// Sets a custom event handler.
  void setEventHandler(EventHandler handler) {
    _eventHandler = handler;
  }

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
    if (!_active) return;

    try {
      _eventSourceSse = http.Client();
      final request = http.Request(
        "GET",
        Uri.parse("$url/webapi/stream?channel=$_sessionId"),
      );
      request.headers["Cookie"] = "_forward_auth=$_token";
      request.headers["Accept"] = "text/event-stream";
      request.headers["Cache-Control"] = "no-cache";

      debugPrint("📡 SSE: Connecting to session $_sessionId...");

      final response = await _eventSourceSse!.send(request);
      debugPrint("📡 SSE: Connected with status ${response.statusCode}");

      _eventHandler.onOpen();

      _subscription = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        _handleLine,
        onDone: () {
          debugPrint("📡 SSE: Stream closed");
          _eventHandler.onClosed();
          // Auto-reconnect if still active
          if (_active) {
            debugPrint("🔄 SSE: Reconnecting in 1s...");
            Future.delayed(const Duration(seconds: 1), _connect);
          }
        },
        onError: (error) {
          _eventHandler.onError(error);
          // Auto-reconnect on error if still active
          if (_active) {
            debugPrint("🔄 SSE: Reconnecting in 2s after error...");
            Future.delayed(const Duration(seconds: 2), _connect);
          }
        },
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint("❌ SSE: Connection error: $e");
      _eventHandler.onError(e);
      // Retry connection
      if (_active) {
        debugPrint("🔄 SSE: Retrying in 2s...");
        Future.delayed(const Duration(seconds: 2), _connect);
      }
    }
  }

  void _handleLine(String line) {
    if (line.trim().isEmpty) return;

    // SSE comment (heartbeat) - skip logging
    if (line.startsWith(":")) {
      return;
    }

    // SSE data line
    if (line.startsWith("data:")) {
      final String data = line.substring(5).trim();

      if (data.isEmpty) {
        // Heartbeat - skip logging
        return;
      }

      final messageEvent = MessageEvent(
        data: data,
        event: "message",
      );

      _eventHandler.onMessage("data", messageEvent);
    }
  }

  /// Disconnect from the SSE stream.
  void disconnect() {
    _active = false;
    _subscription?.cancel();
    _subscription = null;
    _eventSourceSse?.close();
    _eventSourceSse = null;
    _eventHandler.onClosed();
    debugPrint("📡 SSE: Disconnected");
  }

  /// Returns true if the client is currently active.
  bool get isActive => _active;
}
