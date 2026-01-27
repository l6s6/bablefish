/// External class representing a Server-Sent Event message.
///
/// Contains the data payload and optional event type and id.
class MessageEvent {
  final String data;
  final String? event;
  final String? id;

  const MessageEvent({
    required this.data,
    this.event,
    this.id,
  });

  @override
  String toString() => 'MessageEvent(event: $event, data: $data, id: $id)';
}

/// Interface for handling SSE events.
///
/// Implementations handle connection lifecycle and message events.
abstract class EventHandler {
  void onOpen();
  void onClosed();
  void onMessage(String event, MessageEvent messageEvent);
  void onError(Object error);
}
