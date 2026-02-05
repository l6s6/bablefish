import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';

/// Abstract base class for handling SSE events.
abstract class SSEHandler {
  /// Called when the SSE connection is opened.
  void onSSEConnectionOpened();

  /// Called when the SSE connection is closed.
  void onSSEConnectionClosed();

  /// Called when an SSE event is received.
  ///
  /// [event] - The event type.
  void onSSEEventReceived(String event, MessageEvent messageEvent);

  /// Called when an SSE error occurs.
  void onSSEError(Object error);
}
