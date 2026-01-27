import 'event_handler.dart';

/// Abstract base class for handling SSE events in the LT context.
///
/// Provides a unified interface for handling SSE connection events
/// that can be implemented by classes like [LTConnection].
abstract class SSEHandler {
  void onSSEConnectionOpened();
  void onSSEConnectionClosed();
  void onSSEEventReceived(String event, MessageEvent messageEvent);
  void onSSEError(Object error);
}
