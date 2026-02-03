import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';

import '../../model/translator_status.dart';
import 'lt_connection.dart';

/// Service that manages the simultaneous translation between two users.
///
/// Handles only LT connection and translation logic.
/// Audio playback and transcript management are handled by other services.
///
/// Workflow:
/// 1. User A creates a room (host)
/// 2. User B joins the room (guest)
/// 3. When both are connected (RoomStatus.connected):
///    - Each user creates their own LT session
///    - Session IDs are exchanged via Firebase
///    - Each user sends audio to their own session
///    - Each user listens to the partner's session for translations
class TranslatorService extends ChangeNotifier {
  LTConnection? _ltConnection; // For sending audio and creating session
  LTConnection? _ownSessionListener; // For listening to own ASR output
  final AudioService _audioService; // For TTS playback

  String? _mySessionId;
  String? _partnerSessionId;
  String? _conversationRecordingPath;

  bool _isTranslating = false;
  TranslatorStatus _status = TranslatorStatus.ready;

  // Backward compatibility for transcript and partner speaking
  final List<String> _transcript = [];
  bool _isPartnerSpeaking = false;
  Timer? _partnerSpeakingTimer;

  // Callbacks for external handling
  Function(TranslatorStatus)? onStatusChanged;
  Function(String)? onOwnAsrReceived; // User's speech recognized
  Function(String)? onPartnerMtReceived; // Partner's translated text
  Function(Uint8List)? onTtsAudioReceived; // TTS audio data for playback
  Function(bool)? onPartnerSpeakingChanged; // Partner speaking activity
  Function(String)? onSessionIdCreated;

  // Legacy callback for backward compatibility
  Function(String)? onTranscriptUpdated;

  // Getters
  bool get isTranslating => _isTranslating;
  TranslatorStatus get status => _status;
  String? get mySessionId => _mySessionId;
  String? get partnerSessionId => _partnerSessionId;
  String? get conversationRecordingPath => _conversationRecordingPath;
  List<String> get transcript => List.unmodifiable(_transcript);
  bool get isPartnerSpeaking => _isPartnerSpeaking;

  /// Constructor
  TranslatorService({AudioService? audioService})
      : _audioService = audioService ?? AudioService();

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
    // Stop any existing translation first to prevent conflicts
    if (_isTranslating) {
      debugPrint(
        "⚠TranslatorService: Translation already active, stopping it first...",
      );
      await stopTranslation();
      // Small delay to ensure cleanup completes
      await Future.delayed(const Duration(milliseconds: 500));
    }

    if (roomData.status != RoomStatus.connected) {
      throw Exception("Room is not connected yet. Wait for partner to join.");
    }

    _updateStatus(TranslatorStatus.initializing);

    // Initialize AudioService first to configure proper AudioContext
    // This prevents TTS playback from interfering with microphone recording
    await _audioService.init();

    // Determine languages
    final myLanguage = currentUser.language;
    final partnerLanguage =
        isHost ? roomData.guest!.language : roomData.host.language;

    debugPrint(
      "TranslatorService: My language: $myLanguage, Partner: $partnerLanguage",
    );

    final String? ltUrl = dotenv.env['LT_URL'];
    final String? ltToken = dotenv.env['LT_TOKEN'];

    if (ltUrl == null || ltUrl.isEmpty) {
      throw Exception("LT_URL not configured in .env file");
    }

    if (ltToken == null || ltToken.isEmpty) {
      throw Exception("LT_TOKEN not configured in .env file");
    }

    debugPrint("TranslatorService: Loaded credentials from .env");

    debugPrint("TranslatorService: Using LT URL: $ltUrl");
    debugPrint("TranslatorService: Token available: ${ltToken.isNotEmpty}");
    debugPrint("TranslatorService: Token length: ${ltToken.length}");

    if (ltToken.isEmpty) {
      throw Exception("LT_TOKEN not configured");
    }

    debugPrint("TranslatorService: Using LT URL: $ltUrl");
    debugPrint("TranslatorService: Token available: ${ltToken.isNotEmpty}");
    debugPrint("TranslatorService: Token length: ${ltToken.length}");

    if (ltToken.isEmpty) {
      throw Exception("LT_TOKEN not configured");
    }

    // Create LT connection
    _ltConnection = LTConnection(
      url: ltUrl,
      token: ltToken,
    );

    // Forward mic audio chunks for conversation recording
    _ltConnection!.onMicrophoneAudioSent = (chunk) {
      _audioService.addMicrophoneAudioToConversation(chunk);
    };

    // Set up callbacks for PARTNER session (receiving their MT output)
    _ltConnection!.onTextReceived = (text) {
      debugPrint("TranslatorService: Partner MT received: '$text'");

      // Call new callback
      onPartnerMtReceived?.call(text);

      // Legacy: Add to transcript WITHOUT emoji (for storage)
      final displayText = "Partner: $text";
      if (_transcript.isEmpty || _transcript.last != displayText) {
        _transcript.add(displayText);
        onTranscriptUpdated?.call(displayText);
        notifyListeners();
      }
    };

    // Track partner speaking activity
    _ltConnection!.onPartnerActivity = (isSpeaking) {
      _handlePartnerSpeaking(isSpeaking);
    };

    // Callback for TTS audio
    _ltConnection!.onTtsAudioReceived = (audioData) {
      debugPrint(
          "🎵 TranslatorService: TTS audio received (${audioData.length} bytes)");

      // Forward to external callback if set
      onTtsAudioReceived?.call(audioData);

      // Also play directly via AudioService
      _audioService.playTtsAudio(audioData);
    };

    _ltConnection!.onSessionIdReceived = (sessionId) {
      _mySessionId = sessionId;
      onSessionIdCreated?.call(sessionId);
      debugPrint("TranslatorService: My session ID: $sessionId");
    };

    // Start session - translate MY language to PARTNER's language
    // So partner hears me in their language
    _mySessionId = await _ltConnection!.startSession(
      sourceLanguage: myLanguage,
      targetLanguage: partnerLanguage,
    );

    _updateStatus(TranslatorStatus.sessionCreated);
    debugPrint("TranslatorService: Session created: $_mySessionId");

    return _mySessionId!;
  }

  /// Start listening to partner's session and begin translation.
  ///
  /// Call this after both users have exchanged session IDs via Firebase.
  ///
  /// [partnerSessionId] - The partner's LT session ID from Firebase
  Future<void> startTranslation(String partnerSessionId) async {
    // Guard: Prevent double start
    if (_isTranslating) {
      debugPrint(
        "⚠️ TranslatorService: Translation already running, ignoring duplicate start",
      );
      return;
    }

    if (_ltConnection == null) {
      throw Exception(
        "Translation not initialized. Call initializeTranslation first.",
      );
    }

    // Guard: Check if we already have listeners set up for this partner
    if (_ownSessionListener != null || _partnerSessionId == partnerSessionId) {
      debugPrint(
        "⚠️ TranslatorService: Listeners already configured, skipping duplicate setup",
      );
      // But we can still start recording/translation if not active
      if (!_isTranslating) {
        await _ltConnection!.startRecording();
        _isTranslating = true;
        _updateStatus(TranslatorStatus.translating);
        notifyListeners();
      }
      return;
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
      debugPrint("TranslatorService: Own ASR received: '$text'");

      // Call new callback
      onOwnAsrReceived?.call(text);

      // Legacy: Add to transcript WITHOUT emoji (for storage)
      final displayText = "You: $text";
      if (_transcript.isEmpty || _transcript.last != displayText) {
        _transcript.add(displayText);
        onTranscriptUpdated?.call(displayText);
        notifyListeners();
      }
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
    _updateStatus(TranslatorStatus.translating);
    notifyListeners();

    debugPrint("TranslatorService: Translation started");
  }

  /// Stop the translation session.
  Future<void> stopTranslation() async {
    debugPrint("TranslatorService: Stopping translation...");

    _isTranslating = false;

    // Cancel partner speaking timer
    _partnerSpeakingTimer?.cancel();
    _partnerSpeakingTimer = null;
    _isPartnerSpeaking = false;

    // Stop TTS playback
    await _audioService.stopTtsPlayback();

    // Stop own session listener first (SSE connection)
    if (_ownSessionListener != null) {
      try {
        await _ownSessionListener!.endSession();
        _ownSessionListener!.dispose();
      } catch (e) {
        debugPrint("⚠️ Error disposing own session listener: $e");
      }
      _ownSessionListener = null;
      debugPrint("TranslatorService: Own session listener closed");
    }

    // Stop main LT connection (recording + SSE)
    if (_ltConnection != null) {
      try {
        await _ltConnection!.endSession();
        _ltConnection!.dispose();
      } catch (e) {
        debugPrint("⚠️ Error disposing main LT connection: $e");
      }
      _ltConnection = null;
      debugPrint("TranslatorService: Main LT connection closed");
    }

    // Clear session IDs
    _mySessionId = null;
    _partnerSessionId = null;

    // Clear transcript (important for clean re-join)
    _transcript.clear();
    debugPrint("🗑️ TranslatorService: Transcript cleared");

    _updateStatus(TranslatorStatus.ended);
    notifyListeners();

    debugPrint("TranslatorService: Translation stopped");
  }

  /// Pause audio recording (mute).
  void pauseAudio() {
    _ltConnection?.pauseAudio();
    _updateStatus(TranslatorStatus.muted);
    notifyListeners();
  }

  /// Resume audio recording (unmute).
  void unpauseAudio() {
    _ltConnection?.unpauseAudio();
    _updateStatus(TranslatorStatus.translating);
    notifyListeners();
  }

  /// Set TTS volume (0-100).
  void setTTSVolume(int volume) {
    _audioService.setTtsVolumePercent(volume);
    debugPrint("TranslatorService: TTS volume set to $volume");
    notifyListeners();
  }

  /// Clear the transcript (legacy support).
  void clearTranscript() {
    _transcript.clear();
    notifyListeners();
  }

  /// Start recording a merged conversation audio track (mic + TTS).
  Future<void> startConversationRecording() async {
    _conversationRecordingPath =
        await _audioService.startConversationRecording();
  }

  /// Stop recording the merged conversation audio track.
  Future<String?> stopConversationRecording() async {
    _conversationRecordingPath =
        await _audioService.stopConversationRecording();
    return _conversationRecordingPath;
  }

  /// Handle partner speaking activity with auto-reset timer.
  void _handlePartnerSpeaking(bool isSpeaking) {
    _partnerSpeakingTimer?.cancel();

    if (isSpeaking) {
      if (!_isPartnerSpeaking) {
        _isPartnerSpeaking = true;
        debugPrint("TranslatorService: Partner started speaking");
        onPartnerSpeakingChanged?.call(true);
        notifyListeners();
      }

      // Reset timer on every activity
      _partnerSpeakingTimer = Timer(const Duration(milliseconds: 1500), () {
        if (_isPartnerSpeaking) {
          _isPartnerSpeaking = false;
          debugPrint("TranslatorService: Partner stopped speaking (timeout)");
          onPartnerSpeakingChanged?.call(false);
          notifyListeners();
        }
      });
    } else {
      if (_isPartnerSpeaking) {
        _isPartnerSpeaking = false;
        debugPrint("TranslatorService: Partner stopped speaking (signal)");
        onPartnerSpeakingChanged?.call(false);
        notifyListeners();
      }
    }
  }

  void _updateStatus(TranslatorStatus newStatus) {
    _status = newStatus;
    onStatusChanged?.call(newStatus);
    debugPrint("TranslatorService: Status: ${newStatus.displayName}");
  }

  @override
  void dispose() {
    _partnerSpeakingTimer?.cancel();
    _audioService.dispose();
    _ltConnection?.dispose();
    _ownSessionListener?.dispose();
    super.dispose();
  }
}
