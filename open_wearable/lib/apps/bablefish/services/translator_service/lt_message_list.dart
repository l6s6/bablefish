import 'dart:collection';

import 'lt_message.dart';

/// Manages a list of LT messages with size limit.
///
/// Automatically removes old messages when [maxSize] is exceeded.
/// Tracks whether new messages have been added since last check.
class LTMessageList {
  // ÄNDERUNG: Verwende Queue statt LinkedList da Dart's LinkedList
  // einen anderen API hat (erfordert LinkedListEntry)
  final Queue<LTMessage> _msgList = Queue<LTMessage>();
  final int maxSize;
  bool _hasNewMsg = false;

  LTMessageList({this.maxSize = 100});

  /// Add a new message from JSON data.
  void add(Map<String, dynamic> messageJson) {
    final message = LTMessage(messageJson);
    _msgList.add(message);
    _hasNewMsg = true;

    // Remove old messages if exceeding max size
    while (_msgList.length > maxSize) {
      _msgList.removeFirst();
    }
  }

  @override
  String toString() {
    return _msgList.map((msg) => msg.toString()).join('\n');
  }

  /// Returns true if new messages have been added since last check.
  /// Resets the flag after checking.
  bool hasNewMsg() {
    final result = _hasNewMsg;
    _hasNewMsg = false;
    return result;
  }

  /// Returns the newest (most recent) message or null if empty.
  LTMessage? getNewestMsg() {
    return _msgList.isNotEmpty ? _msgList.last : null;
  }

  /// Returns all messages as unmodifiable list.
  List<LTMessage> get messages => List.unmodifiable(_msgList.toList());

  /// Number of messages in the list.
  int get length => _msgList.length;

  /// Clear all messages.
  void clear() {
    _msgList.clear();
    _hasNewMsg = false;
  }
}
