import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';

import 'event_handler.dart';

/// Default implementation of [EventHandler] with debug logging.
///
/// Provides basic logging for all SSE events. Can be extended
/// for custom behavior.
class DefaultEventHandler implements EventHandler {
  @override
  void onOpen() {
    debugPrint('📡 SSE connection opened');
  }

  @override
  void onClosed() {
    debugPrint('📡 SSE connection closed');
  }

  @override
  void onMessage(String event, MessageEvent messageEvent) {
    debugPrint('📨 SSE message received: $event - ${messageEvent.data}');
  }

  @override
  void onError(Object error) {
    debugPrint('❌ SSE error: $error');
  }
}
