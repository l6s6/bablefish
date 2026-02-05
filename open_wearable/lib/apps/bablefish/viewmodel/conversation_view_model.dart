import 'package:flutter/foundation.dart';

/// ViewModel for managing the conversation transcript.
///
/// Handles:
/// - Storing and managing transcript messages
/// - Deduplication of messages
/// - Partner speaking status
class ConversationViewModel extends ChangeNotifier {
  static const String _kUserPrefix = "You:";
  static const String _kGuestPrefix = "Partner:";

  final List<String> _transcript = [];
  bool _isConnected = false;
  bool _isPartnerSpeaking = false;

  // Getters for View
  List<String> get transcript => List.unmodifiable(_transcript);
  bool get isConnected => _isConnected;
  bool get isPartnerSpeaking => _isPartnerSpeaking;

  /// Add a message from the user (ASR).
  void addUserMessage(String text) {
    if (text.trim().isEmpty) return;

    final displayText = "$_kUserPrefix $text";

    // Deduplication
    if (_transcript.isNotEmpty && _transcript.last == displayText) {
      return;
    }

    _transcript.add(displayText);
    notifyListeners();
  }

  /// Add a message from the partner (MT).
  void addPartnerMessage(String text) {
    if (text.trim().isEmpty) return;

    //final displayText = "Partner: $text";
    final displayText = "$_kGuestPrefix $text";

    // Deduplication
    if (_transcript.isNotEmpty && _transcript.last == displayText) {
      debugPrint("ConversationViewModel: Skipping duplicate partner message");
      return;
    }

    _transcript.add(displayText);
    debugPrint("ConversationViewModel: Partner message added: '$text'");
    notifyListeners();
  }

  /// Set partner speaking status.
  void setPartnerSpeaking(bool isSpeaking) {
    if (_isPartnerSpeaking != isSpeaking) {
      _isPartnerSpeaking = isSpeaking;
      debugPrint("ConversationViewModel: Partner speaking: $isSpeaking");
      notifyListeners();
    }
  }

  /// Set connection status.
  void setConnected(bool value) {
    if (_isConnected != value) {
      _isConnected = value;
      debugPrint("ConversationViewModel: Connected: $value");
      notifyListeners();
    }
  }

  /// Clear the transcript.
  void clearTranscript() {
    _transcript.clear();
    debugPrint("ConversationViewModel: Transcript cleared");
    notifyListeners();
  }

  /// Get the full transcript as a single string.
  String getFullTranscript() {
    return _transcript.join('\n');
  }
}
