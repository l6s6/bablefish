import 'dart:async';

import 'package:eventsource3/eventsource.dart';
import 'package:open_wearable/apps/bablefish/model/services/translator_service/sse_handler.dart';
class SseClient {

  final String _CONNECTION_ERROR_MESSAGE = "Server won't connect";
  final String _url;
  final SseHandler _sseHandler;
  EventSource? _es;
  StreamSubscription<Event>? _sub;

  SseClient(this._url, this._sseHandler);

  Future<void> initSse() async {
    try {
      // connect() builds + starts (internally calls _start()).
      _es = await EventSource.connect(_url);
    } on EventSourceSubscriptionException {
      print(_CONNECTION_ERROR_MESSAGE);
    }
    _sseHandler.onSSEConnectionOpened();
    _subscribeHandler();
    //Log: subscribe or smh like this.
  }
  Future<void> disconnect() async {
    _sub?.cancel();
    _sub = null;
    _sseHandler.onSSEConnectionClosed();
  }
  void _subscribeHandler() {
    _sub = _es?.listen(_sseHandler.onSSEEventReceived, onError:  _sseHandler.onSSEError, onDone: _sseHandler.onSSEConnectionClosed);
  }
}

