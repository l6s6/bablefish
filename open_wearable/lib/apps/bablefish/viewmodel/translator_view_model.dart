import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';

import '../model/translator_status.dart';
import '../services/translator_service/lt_connection.dart';

/// ViewModel that manages the simultaneous translation between two users.
///
/// Handles:
/// - LT Connection lifecycle management
/// - Translation state (translating, paused, ended)
/// - Partner speaking status
/// - TTS volume control
/// - Conversation recording
class TranslatorViewModel extends ChangeNotifier {
  LTConnection? _ltConnection;
  LTConnection? _ownSessionListener;
  final AudioService _audioService;

  String? _mySessionId;
  String? _partnerSessionId;
  String? _conversationRecordingPath;

  bool _isTranslating = false;
  TranslatorStatus _status = TranslatorStatus.ready;

  final List<String> _transcript = [];
  bool _isPartnerSpeaking = false;
  Timer? _partnerSpeakingTimer;

  // Speaker tracking for message grouping
  String? _lastSpeaker;
  DateTime? _lastMessageTime;
  static const Duration _kMessageGroupingTimeout = Duration(seconds: 3);

  Function(TranslatorStatus)? onStatusChanged;
  Function(String)? onOwnAsrReceived;
  Function(String)? onPartnerMtReceived;
  Function(Uint8List)? onTtsAudioReceived;
  Function(bool)? onPartnerSpeakingChanged;
  Function(String)? onSessionIdCreated;

  Function(String)? onTranscriptUpdated;

  bool get isTranslating => _isTranslating;
  TranslatorStatus get status => _status;
  String? get mySessionId => _mySessionId;
  String? get partnerSessionId => _partnerSessionId;
  String? get conversationRecordingPath => _conversationRecordingPath;
  List<String> get transcript => List.unmodifiable(_transcript);
  bool get isPartnerSpeaking => _isPartnerSpeaking;

  TranslatorViewModel({AudioService? audioService})
      : _audioService = audioService ?? AudioService();

  /// Initialize translation for a room.
  /// Call this when both users are in the room (RoomStatus.connected).
  /// [currentUser] - The current user's data
  /// [roomData] - The room data containing both users' info
  /// [isHost] - Whether the current user is the host
  Future<String> initializeTranslation({
    required User currentUser,
    required RoomData roomData,
    required bool isHost,
  }) async {
    if (roomData.status != RoomStatus.connected) {
      throw Exception('Room is not connected yet. Wait for partner to join.');
    }

    _updateStatus(TranslatorStatus.initializing);

    await _audioService.init();

    final myLanguage = currentUser.language;
    final partnerLanguage =
        isHost ? roomData.guest!.language : roomData.host.language;

    final String? ltUrl = dotenv.env['LT_URL'];
    final String? ltToken = currentUser.ltToken;

    if (ltUrl == null || ltUrl.isEmpty) {
      throw Exception('LT_URL not configured in .env file');
    }

    if (ltToken == null || ltToken.isEmpty) {
      throw Exception('LT_TOKEN not configured in .env file');
    }

    debugPrint('TranslatorViewModel: Loaded credentials from .env');

    debugPrint('TranslatorViewModel: Using LT URL: $ltUrl');
    debugPrint('TranslatorViewModel: Token available: ${ltToken.isNotEmpty}');
    debugPrint('TranslatorViewModel: Token length: ${ltToken.length}');

    if (ltToken.isEmpty) {
      throw Exception('LT_TOKEN not configured');
    }

    debugPrint('TranslatorViewModel: Using LT URL: $ltUrl');
    debugPrint('TranslatorViewModel: Token available: ${ltToken.isNotEmpty}');
    debugPrint('TranslatorViewModel: Token length: ${ltToken.length}');

    if (ltToken.isEmpty) {
      throw Exception('LT_TOKEN not configured');
    }

    _ltConnection = LTConnection(
      url: ltUrl,
      token: ltToken,
      audioService: _audioService,
    );

    _ltConnection!.onMicrophoneAudioSent =
        _audioService.addMicrophoneAudioToConversation;

    _ltConnection!.onTextReceived = (text) {
      debugPrint("TranslatorViewModel: Partner MT received: '$text'");

      onPartnerMtReceived?.call(text);
      _addToTranscript('Partner', text);
    };

    _ltConnection!.onPartnerActivity = _handlePartnerSpeaking;

    _ltConnection!.onTtsAudioReceived = (audioData) {
      debugPrint(
        'TranslatorViewModel: TTS audio received (${audioData.length} bytes)',
      );

      onTtsAudioReceived?.call(audioData);
      _audioService.playTtsAudio(audioData);
    };

    _ltConnection!.onSessionIdReceived = (sessionId) {
      _mySessionId = sessionId;
      onSessionIdCreated?.call(sessionId);
      debugPrint('TranslatorViewModel: My session ID: $sessionId');
    };

    _mySessionId = await _ltConnection!.startSession(
      sourceLanguage: myLanguage,
      targetLanguage: partnerLanguage,
    );

    _updateStatus(TranslatorStatus.sessionCreated);
    debugPrint('TranslatorViewModel: Session created: $_mySessionId');

    return _mySessionId!;
  }

  /// Start listening to partner's session and begin translation.
  /// Call this after both users have exchanged session IDs via Firebase.
  /// [partnerSessionId] - The partner's LT session ID from Firebase
  Future<void> startTranslation(
    String partnerSessionId,
    String? ltToken,
  ) async {
    if (_ltConnection == null) {
      throw Exception(
        'Translation not initialized. Call initializeTranslation first.',
      );
    }

    _partnerSessionId = partnerSessionId;
    debugPrint('TranslatorViewModel: Partner session ID: $partnerSessionId');

    String ltUrl = 'https://lt2srv-backup.iar.kit.edu';

    try {
      if (dotenv.isInitialized) {
        ltUrl = dotenv.env['LT_URL'] ?? ltUrl;
        ltToken ??= dotenv.env['LT_TOKEN'] ?? '';
      }
    } catch (e) {
      debugPrint('TranslatorViewModel: Error loading .env file: $e');
    }
    _ownSessionListener = LTConnection(
      url: ltUrl,
      token: ltToken!,
      audioService: _audioService,
    );

    _ownSessionListener!.onTextReceived = (text) {
      debugPrint("TranslatorViewModel: Own ASR received: '$text'");

      onOwnAsrReceived?.call(text);
      _addToTranscript('You', text);
    };

    _ownSessionListener!.setMessageFilter('asr');

    debugPrint('TranslatorViewModel: Listening to own session: $_mySessionId');
    _ownSessionListener!.startListening(_mySessionId!);

    _ltConnection!.setMessageFilter('mt');

    debugPrint(
      'TranslatorViewModel: Listening to partner session: $partnerSessionId',
    );
    _ltConnection!.startListening(partnerSessionId);
    await _ltConnection!.startRecording(_audioService.getCurrentMicrophone());

    _isTranslating = true;
    _updateStatus(TranslatorStatus.translating);
    notifyListeners();

    debugPrint('TranslatorViewModel: Translation started');
  }

  Future<void> stopTranslation() async {
    debugPrint('TranslatorViewModel: Stopping translation...');

    _isTranslating = false;
    await _audioService.stopTtsPlayback();

    if (_ownSessionListener != null) {
      await _ownSessionListener!.endSession();
      _ownSessionListener = null;
      debugPrint('TranslatorViewModel: Own session listener closed');
    }

    if (_ltConnection != null) {
      await _ltConnection!.endSession();
      _ltConnection = null;
      debugPrint('TranslatorViewModel: Main LT connection closed');
    }

    _mySessionId = null;
    _partnerSessionId = null;

    _updateStatus(TranslatorStatus.ended);
    notifyListeners();

    debugPrint('TranslatorViewModel: Translation stopped');
  }

  void pauseAudio() {
    _ltConnection?.pauseAudio();
    _updateStatus(TranslatorStatus.muted);
    notifyListeners();
  }

  void unpauseAudio() {
    _ltConnection?.unpauseAudio();
    _updateStatus(TranslatorStatus.translating);
    notifyListeners();
  }

  void setTTSVolume(int volume) {
    _audioService.setTtsVolumePercent(volume);
    debugPrint('TranslatorViewModel: TTS volume set to $volume');
    notifyListeners();
  }

  void clearTranscript() {
    _transcript.clear();
    _lastSpeaker = null;
    _lastMessageTime = null;
    notifyListeners();
  }

  /// Adds a message to the transcript with intelligent grouping.
  /// Messages from the same speaker within the timeout window are joined.
  /// If both speakers talk simultaneously, separate entries are created.
  void _addToTranscript(String speaker, String text) {
    final now = DateTime.now();
    final trimmedText = text.trim();

    if (trimmedText.isEmpty) return;

    // Check if we should append to the last message or create a new one
    final bool shouldAppend = _lastSpeaker == speaker &&
        _lastMessageTime != null &&
        now.difference(_lastMessageTime!) < _kMessageGroupingTimeout;

    if (shouldAppend && _transcript.isNotEmpty) {
      // Append to the last message
      final lastEntry = _transcript.last;
      final prefix = '$speaker: ';

      if (lastEntry.startsWith(prefix)) {
        // Remove the old entry and add the combined one
        final existingText = lastEntry.substring(prefix.length);
        _transcript.removeLast();
        final combinedText = '$prefix$existingText $trimmedText';
        _transcript.add(combinedText);

        debugPrint('TranslatorViewModel: Appended to $speaker message');
        onTranscriptUpdated?.call(combinedText);
      } else {
        // Fallback: add as new entry
        final displayText = '$prefix$trimmedText';
        _transcript.add(displayText);
        onTranscriptUpdated?.call(displayText);
      }
    } else {
      // Create a new entry
      final displayText = '$speaker: $trimmedText';
      _transcript.add(displayText);

      debugPrint('TranslatorViewModel: New message from $speaker');
      onTranscriptUpdated?.call(displayText);
    }

    _lastSpeaker = speaker;
    _lastMessageTime = now;
    notifyListeners();
  }

  Future<void> startConversationRecording() async {
    _conversationRecordingPath =
        await _audioService.startConversationRecording();
  }

  Future<String?> stopConversationRecording() async {
    _conversationRecordingPath =
        await _audioService.stopConversationRecording();
    return _conversationRecordingPath;
  }

  void _handlePartnerSpeaking(bool isSpeaking) {
    _partnerSpeakingTimer?.cancel();

    if (isSpeaking) {
      if (!_isPartnerSpeaking) {
        _isPartnerSpeaking = true;
        debugPrint('TranslatorViewModel: Partner started speaking');
        onPartnerSpeakingChanged?.call(true);
        notifyListeners();
      }

      _partnerSpeakingTimer = Timer(const Duration(milliseconds: 1500), () {
        if (_isPartnerSpeaking) {
          _isPartnerSpeaking = false;
          debugPrint('TranslatorViewModel: Partner stopped speaking (timeout)');
          onPartnerSpeakingChanged?.call(false);
          notifyListeners();
        }
      });
    } else {
      if (_isPartnerSpeaking) {
        _isPartnerSpeaking = false;
        debugPrint('TranslatorViewModel: Partner stopped speaking (signal)');
        onPartnerSpeakingChanged?.call(false);
        notifyListeners();
      }
    }
  }

  void _updateStatus(TranslatorStatus newStatus) {
    _status = newStatus;
    onStatusChanged?.call(newStatus);
    debugPrint('TranslatorViewModel: Status: ${newStatus.displayName}');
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
