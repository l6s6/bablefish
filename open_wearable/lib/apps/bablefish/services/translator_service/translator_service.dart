import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';

import 'lt_connection.dart';

/// Service that manages the simultaneous translation between two users.
///
/// Workflow:
/// 1. User A creates a room (host)
/// 2. User B joins the room (guest)
/// 3. When both are connected (RoomStatus.connected):
///    - Each user creates their own LT session
///    - Session IDs are exchanged via Firebase
///    - Each user sends audio to their own session
///    - Each user listens to the partner's session for translations
///
/// This enables real-time bidirectional translation like an interpreter.
class TranslatorService extends ChangeNotifier {
  LTConnection? _ltConnection; // For sending audio and creating session
  LTConnection? _ownSessionListener; // For listening to own ASR output

  String? _mySessionId;
  String? _partnerSessionId;

  bool _isTranslating = false;
  String _status = "Bereit";

  // Partner speaking status
  bool _isPartnerSpeaking = false;
  Timer? _partnerSpeakingTimer;

  final List<String> _transcript = [];

  // Callbacks
  Function(String)? onStatusChanged;
  Function(String)? onTranscriptUpdated;
  Function(String)? onSessionIdCreated;
  Function(bool)? onPartnerSpeakingChanged;

  // Getters
  bool get isTranslating => _isTranslating;
  String get status => _status;
  List<String> get transcript => List.unmodifiable(_transcript);
  String? get mySessionId => _mySessionId;
  String? get partnerSessionId => _partnerSessionId;
  bool get isPartnerSpeaking => _isPartnerSpeaking;

  /// Initialize translation for a room.
  ///
  /// Call this when both users are in the room (RoomStatus.connected).
  ///
  /// [currentUser] - The current user's data
  /// [roomData] - The room data containing both users' info
  /// [isHost] - Whether the current user is the host
  Future<String> initializeTranslation({
    required User currentUser,
    required RoomData roomData,
    required bool isHost,
  }) async {
    if (roomData.status != RoomStatus.connected) {
      throw Exception("Room is not connected yet. Wait for partner to join.");
    }

    _updateStatus("Initialisiere Übersetzung...");

    // Determine languages
    final myLanguage = currentUser.language;
    final partnerLanguage =
        isHost ? roomData.guest!.language : roomData.host.language;

    debugPrint(
      "🌍 TranslatorService: My language: $myLanguage, Partner: $partnerLanguage",
    );

    // Get LT credentials from environment with fallback values
    String ltUrl = 'https://lt2srv-backup.iar.kit.edu';
    String ltToken =
        'T0ZEBzL9vg8yan482OgPSllkmglCT8oyvnDtb0gi_mk=|1770042912|pse202526@lt.edu';

    try {
      // Try to get from .env first
      if (dotenv.isInitialized) {
        ltUrl = dotenv.env['LT_URL'] ?? ltUrl;
        ltToken = dotenv.env['LT_TOKEN'] ?? ltToken;
        debugPrint("🔑 TranslatorService: Loaded credentials from .env");
      } else {
        debugPrint(
          "⚠️ TranslatorService: dotenv not initialized, using fallback values",
        );
      }
    } catch (e) {
      debugPrint(
        "⚠️ TranslatorService: Error accessing dotenv: $e, using fallback values",
      );
    }

    debugPrint("🔑 TranslatorService: Using LT URL: $ltUrl");
    debugPrint("🔑 TranslatorService: Token available: ${ltToken.isNotEmpty}");
    debugPrint("🔑 TranslatorService: Token length: ${ltToken.length}");

    if (ltToken.isEmpty) {
      throw Exception("LT_TOKEN not configured");
    }

    // Create LT connection
    _ltConnection = LTConnection(
      url: ltUrl,
      token: ltToken,
    );

    // Set up callbacks for PARTNER session (receiving their MT output)
    _ltConnection!.onTextReceived = (text) {
      // Mark as partner's translated message
      final displayText = "Partner: $text";

      // Deduplication: Check if this message was already added
      if (_transcript.isNotEmpty && _transcript.last == displayText) {
        debugPrint(
            "⏭️ TranslatorService: Skipping duplicate Partner MT: '$text'");
        return;
      }

      debugPrint("📥 TranslatorService: Partner MT received: '$text'");
      _transcript.add(displayText); // Add at end instead of beginning

      debugPrint(
          "📊 TranslatorService: Transcript now has ${_transcript.length} items");

      // Notify callback listeners
      onTranscriptUpdated?.call(displayText);

      notifyListeners();
    };

    // Track partner speaking activity
    _ltConnection!.onPartnerActivity = (isSpeaking) {
      _setPartnerSpeaking(isSpeaking);
    };

    _ltConnection!.onSessionIdReceived = (sessionId) {
      _mySessionId = sessionId;
      onSessionIdCreated?.call(sessionId);
      debugPrint("📋 TranslatorService: My session ID: $sessionId");
    };

    // Start session - translate MY language to PARTNER's language
    // So partner hears me in their language
    _mySessionId = await _ltConnection!.startSession(
      sourceLanguage: myLanguage,
      targetLanguage: partnerLanguage,
    );

    _updateStatus("Session erstellt: $_mySessionId");
    debugPrint("✅ TranslatorService: Session created: $_mySessionId");

    return _mySessionId!;
  }

  /// Start listening to partner's session and begin translation.
  ///
  /// Call this after both users have exchanged session IDs via Firebase.
  ///
  /// [partnerSessionId] - The partner's LT session ID from Firebase
  Future<void> startTranslation(String partnerSessionId) async {
    if (_ltConnection == null) {
      throw Exception(
        "Translation not initialized. Call initializeTranslation first.",
      );
    }

    _partnerSessionId = partnerSessionId;
    debugPrint("📡 TranslatorService: Partner session ID: $partnerSessionId");

    // Get credentials for creating listener connection
    String ltUrl = 'https://lt2srv-backup.iar.kit.edu';
    String ltToken =
        'T0ZEBzL9vg8yan482OgPSllkmglCT8oyvnDtb0gi_mk=|1770042912|pse202526@lt.edu';

    try {
      if (dotenv.isInitialized) {
        ltUrl = dotenv.env['LT_URL'] ?? ltUrl;
        ltToken = dotenv.env['LT_TOKEN'] ?? ltToken;
      }
    } catch (e) {
      // Use fallback values
    }

    // Create a separate connection to listen to OWN session (for ASR output)
    _ownSessionListener = LTConnection(
      url: ltUrl,
      token: ltToken,
    );

    _ownSessionListener!.onTextReceived = (text) {
      // Mark as own ASR output
      final displayText = "You: $text";

      // Deduplication: Check if this message was already added
      if (_transcript.isNotEmpty && _transcript.last == displayText) {
        debugPrint("⏭️ TranslatorService: Skipping duplicate Own ASR: '$text'");
        return;
      }

      debugPrint("📥 TranslatorService: Own ASR received: '$text'");
      _transcript.add(displayText); // Add at end instead of beginning

      debugPrint(
          "📊 TranslatorService: Transcript now has ${_transcript.length} items");

      onTranscriptUpdated?.call(displayText);
      notifyListeners();
    };

    // Set filter to only receive ASR messages from own session
    _ownSessionListener!.setMessageFilter('asr');

    // Start listening to OWN session (to see what we said)
    debugPrint("📡 TranslatorService: Listening to own session: $_mySessionId");
    _ownSessionListener!.startListening(_mySessionId!);

    // Set filter to only receive MT messages from partner's session
    _ltConnection!.setMessageFilter('mt');

    // Start listening to partner's session (to receive their translations)
    debugPrint(
      "📡 TranslatorService: Listening to partner session: $partnerSessionId",
    );
    _ltConnection!.startListening(partnerSessionId);

    // Start recording and sending audio
    await _ltConnection!.startRecording();

    _isTranslating = true;
    _updateStatus("Live-Übersetzung aktiv 🎙️");
    notifyListeners();

    debugPrint("✅ TranslatorService: Translation started");
  }

  /// Stop the translation session.
  Future<void> stopTranslation() async {
    debugPrint("🛑 TranslatorService: Stopping translation...");

    _isTranslating = false;

    // Stop own session listener first (SSE connection)
    if (_ownSessionListener != null) {
      await _ownSessionListener!.endSession();
      _ownSessionListener = null;
      debugPrint("✅ TranslatorService: Own session listener closed");
    }

    // Stop main LT connection (recording + SSE)
    if (_ltConnection != null) {
      await _ltConnection!.endSession();
      _ltConnection = null;
      debugPrint("✅ TranslatorService: Main LT connection closed");
    }

    _mySessionId = null;
    _partnerSessionId = null;

    _updateStatus("Beendet");
    notifyListeners();

    debugPrint("✅ TranslatorService: Translation stopped");
  }

  /// Pause audio recording (mute).
  void pauseAudio() {
    _ltConnection?.pauseAudio();
    _updateStatus("Stummgeschaltet 🔇");
    notifyListeners();
  }

  /// Resume audio recording (unmute).
  void unpauseAudio() {
    _ltConnection?.unpauseAudio();
    _updateStatus("Live-Übersetzung aktiv 🎙️");
    notifyListeners();
  }

  /// Set TTS playback volume (0-100).
  /// Updates volume in real-time for both connections.
  void setTTSVolume(int volume) {
    _ltConnection?.setTTSVolume(volume);
    _ownSessionListener?.setTTSVolume(volume);
    debugPrint("🔊 TranslatorService: TTS volume set to $volume");
  }

  /// Clear the transcript.
  void clearTranscript() {
    _transcript.clear();
    notifyListeners();
  }

  /// Set partner speaking status with auto-reset timer
  void _setPartnerSpeaking(bool isSpeaking) {
    // Always cancel existing timer
    _partnerSpeakingTimer?.cancel();

    if (isSpeaking) {
      // Partner is speaking - show indicator
      if (!_isPartnerSpeaking) {
        _isPartnerSpeaking = true;
        debugPrint("🎤 TranslatorService: Partner started speaking");
        onPartnerSpeakingChanged?.call(true);
        notifyListeners();
      }

      // Reset the auto-hide timer every time we get activity
      // This keeps the indicator visible as long as ASR messages arrive
      _partnerSpeakingTimer = Timer(const Duration(milliseconds: 1500), () {
        if (_isPartnerSpeaking) {
          _isPartnerSpeaking = false;
          debugPrint(
              "🎤 TranslatorService: Partner stopped speaking (timeout)");
          onPartnerSpeakingChanged?.call(false);
          notifyListeners();
        }
      });
    } else {
      // Explicit stop signal received
      if (_isPartnerSpeaking) {
        _isPartnerSpeaking = false;
        debugPrint("🎤 TranslatorService: Partner stopped speaking (signal)");
        onPartnerSpeakingChanged?.call(false);
        notifyListeners();
      }
    }
  }

  void _updateStatus(String newStatus) {
    _status = newStatus;
    onStatusChanged?.call(newStatus);
    debugPrint("📊 TranslatorService: Status: $newStatus");
  }

  @override
  void dispose() {
    _partnerSpeakingTimer?.cancel();
    _ltConnection?.dispose();
    super.dispose();
  }
}
