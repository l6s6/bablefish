import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';

/// Abstract base class for handling SSE events.
abstract class SSEHandler {
  void onSSEConnectionOpened();

  void onSSEConnectionClosed();

  void onSSEEventReceived(String event, MessageEvent messageEvent);

  void onSSEError(Object error);
}