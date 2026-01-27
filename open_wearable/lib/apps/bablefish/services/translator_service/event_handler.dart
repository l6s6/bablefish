import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';

/// Interface for handling SSE events.
///
/// Implementations handle connection lifecycle and message events.
abstract class EventHandler {
  void onOpen();
  void onClosed();
  void onMessage(String event, MessageEvent messageEvent);
  void onError(Object error);
}
