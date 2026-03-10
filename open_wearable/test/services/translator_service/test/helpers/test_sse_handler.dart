import 'dart:async';

import 'package:open_wearable/apps/bablefish/services/translator_service/message_event.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/sse_handler.dart';

class RecordingSSEHandler implements SSEHandler {
  final List<MessageEvent> events = <MessageEvent>[];
  final List<String> eventNames = <String>[];
  final List<Object> errors = <Object>[];

  final Completer<void> opened = Completer<void>();
  final Completer<void> firstEvent = Completer<void>();

  int openCount = 0;
  int closeCount = 0;

  @override
  void onSSEConnectionOpened() {
    openCount += 1;
    if (!opened.isCompleted) {
      opened.complete();
    }
  }

  @override
  void onSSEConnectionClosed() {
    closeCount += 1;
  }

  @override
  void onSSEEventReceived(String event, MessageEvent messageEvent) {
    eventNames.add(event);
    events.add(messageEvent);
    if (!firstEvent.isCompleted) {
      firstEvent.complete();
    }
  }

  @override
  void onSSEError(Object error) {
    errors.add(error);
  }
}
