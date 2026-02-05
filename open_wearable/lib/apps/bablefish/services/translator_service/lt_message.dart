import 'dart:convert';

/// Represents a single LT (Lecture Translator) message.
class LTMessage {
  final Map<String, dynamic> message;

  LTMessage(this.message);

  @override
  String toString() => jsonEncode(message);

  String? get text {
    final seq = message['seq']?.toString();
    if (seq != null && seq.isNotEmpty) return seq;

    final textField = message['text']?.toString();
    if (textField != null && textField.isNotEmpty) return textField;

    return null;
  }

  String? get sender => message['sender']?.toString();

  bool get isUnstable => message['unstable'] == true;

  bool get speechSegmentEnds => message['speech_segment_ends'] ?? true;

  bool get hasLinkedData => message['linkedData'] == true;

  String? get control => message['controll']?.toString();

  String? get signal => message['signal']?.toString();

  /// Returns the TTS audio path if present.
  String? getTtsPath() {
    if (!hasLinkedData) return null;

    for (var key in message.keys) {
      final value = message[key];
      if (value is String && value.contains('/ltapi')) {
        return value;
      }
    }
    return null;
  }
}
