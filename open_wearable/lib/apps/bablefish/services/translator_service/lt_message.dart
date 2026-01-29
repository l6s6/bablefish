import 'dart:convert';

/// Represents a single LT (Lecture Translator) message.
///
/// Wraps a JSON message received from the LT server with
/// convenient accessors for common fields.
class LTMessage {
  final Map<String, dynamic> message;

  LTMessage(this.message);

  @override
  String toString() => jsonEncode(message);

  /// The text sequence content.
  /// Checks both 'seq' (for ASR/MT) and 'text' (for TTS) fields.
  String? get text {
    final seq = message['seq']?.toString();
    if (seq != null && seq.isNotEmpty) return seq;

    final textField = message['text']?.toString();
    if (textField != null && textField.isNotEmpty) return textField;

    return null;
  }

  /// The sender of the message.
  String? get sender => message['sender']?.toString();

  /// Whether this is an unstable/preliminary transcription.
  bool get isUnstable => message['unstable'] == true;

  /// Whether this marks the end of a speech segment.
  bool get speechSegmentEnds => message['speech_segment_ends'] ?? true;

  /// Whether this message contains linked data (e.g., TTS audio).
  bool get hasLinkedData => message['linkedData'] == true;

  /// Control command if this is a control message.
  String? get control => message['controll']?.toString();

  /// Signal type (e.g., 'speech_segment_start', 'speech_segment_end')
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
