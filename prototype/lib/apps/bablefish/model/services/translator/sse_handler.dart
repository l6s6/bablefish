import 'package:eventsource3/eventsource.dart';

/// Callback contract for handling Server-Sent Events (SSE) lifecycle events,
/// incoming messages, and error conditions.
abstract class SseHandler {
  /// Called when the SSE connection has been established and the client is ready
  /// to receive events.
  void onSSEConnectionOpened();
  /// Called when the SSE connection has been closed.
  ///
  void onSSEConnectionClosed();
  /// Called whenever an SSE event is received from the stream.
  ///
  void onSSEEventReceived(Event event);
  /// Called when an error occurs while connecting to the SSE endpoint, reading
  /// from the stream, or processing an event.
  void onSSEError(Object error, [StackTrace? stackTrace]);
}
