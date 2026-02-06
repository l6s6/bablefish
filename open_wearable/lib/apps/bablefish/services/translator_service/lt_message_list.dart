import 'dart:collection';

import 'lt_message.dart';

/// Manages a list of LT messages with size limit.
///
/// Automatically removes old messages when [maxSize] is exceeded.
/// Tracks whether new messages have been added since last check.
class LTMessageList {
  static const _kMaxMessages = 100;

  final Queue<LTMessage> _msgList = Queue<LTMessage>();
  final int maxSize;

  LTMessageList({this.maxSize = _kMaxMessages});

  /// Adds a new message to the list.
  ///
  /// If the list exceeds [maxSize], the oldest message is removed.
  void add(Map<String, dynamic> messageJson) {
    final message = LTMessage(messageJson);
    _msgList.add(message);

    while (_msgList.length > maxSize) {
      _msgList.removeFirst();
    }
  }

  @override
  String toString() {
    return _msgList.map((msg) => msg.toString()).join('\n');
  }

  List<LTMessage> get messages => List.unmodifiable(_msgList.toList());

  int get length => _msgList.length;

  /// Clears the message list.
  void clear() {
    _msgList.clear();
  }
}
