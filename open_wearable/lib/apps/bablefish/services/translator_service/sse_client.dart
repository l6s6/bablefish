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
    // Check active flag at the very start
    if (!_active) {
      debugPrint("📡 SSE: _connect called but not active, skipping");
      return;
    }

    try {
      // Cancel old subscription and close old client before creating new one
      await _subscription?.cancel();
      _subscription = null;
      _eventSourceSse?.close();

      // Check again after async operations
      if (!_active) {
        debugPrint("📡 SSE: Became inactive during cleanup, stopping");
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

      debugPrint("📡 SSE: Connecting to session $_sessionId...");

      final response = await _eventSourceSse!.send(request);

      // Check active again after connection
      if (!_active) {
        debugPrint("📡 SSE: Became inactive after connection, closing");
        _eventSourceSse?.close();
        return;
      }

      if (response.statusCode != 200) {
        debugPrint(
            "❌ SSE: Connection failed with status ${response.statusCode}");
        if (_active) {
          debugPrint("🔄 SSE: Retrying in 2s...");
          Future.delayed(const Duration(seconds: 2), () {
            if (_active) _connect();
          });
        }
        return;
      }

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
            Future.delayed(const Duration(seconds: 1), () {
              if (_active) _connect();
            });
          }
        },
        onError: (error) {
          _eventHandler.onError(error);
          // Auto-reconnect on error if still active
          if (_active) {
            debugPrint("🔄 SSE: Reconnecting in 2s after error...");
            Future.delayed(const Duration(seconds: 2), () {
              if (_active) _connect();
            });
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
        Future.delayed(const Duration(seconds: 2), () {
          if (_active) _connect();
        });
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
    debugPrint("📡 SSE: Disconnecting...");

    // Set active to false FIRST to stop any reconnect attempts
    _active = false;

    // Cancel subscription
    _subscription?.cancel();
    _subscription = null;

    // Close HTTP client
    _eventSourceSse?.close();
    _eventSourceSse = null;

    // Clear session info
    _sessionId = null;
    _token = null;

    _eventHandler.onClosed();

    debugPrint("✅ SSE: Disconnected successfully");
  }

  /// Returns true if the client is currently active.
  bool get isActive => _active;
}
