import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/translator_view_model.dart';
import 'package:permission_handler/permission_handler.dart';

/// ViewModel for managing conversation/translation state.
///
/// Handles:
/// - LT Connection initialization and management
/// - Storing and managing transcript messages
/// - Partner speaking status
/// - Recording of conversations
class ConversationViewModel extends ChangeNotifier {
  static const String _kTitlePrefix = 'Conversation with';
  final TranslatorViewModel _translatorViewModel;
  final RecordingViewModel _recordingViewModel;

  bool _isConnected = false;

  String? _mySessionId;
  bool _isTranslationActive = false;
  bool _hasTranslationError = false;

  DateTime? _startTime;
  String? _cachedPartnerName;
  bool _isRecordingSaved = false;
  bool _bothAllowRecording = false;
  bool _isMuted = false;

  // Callback to notify RoomViewModel when session ID is created
  Function(String sessionId)? onSessionIdCreated;

  ConversationViewModel({
    TranslatorViewModel? translatorViewModel,
    required RecordingViewModel recordingViewModel,
  })  : _translatorViewModel = translatorViewModel ?? TranslatorViewModel(),
        _recordingViewModel = recordingViewModel {
    _setupTranslatorCallbacks();
  }

  // Getters for View - use TranslatorViewModel's transcript directly
  List<String> get transcript => _translatorViewModel.transcript;
  bool get isConnected => _isConnected;
  bool get isPartnerSpeaking => _translatorViewModel.isPartnerSpeaking;
  bool get isTranslationActive => _isTranslationActive;
  bool get hasTranslationError => _hasTranslationError;
  TranslatorStatus get translationStatus => _translatorViewModel.status;
  String? get mySessionId => _mySessionId;
  bool get isRecording => _bothAllowRecording;
  bool get isMuted => _isMuted;
  TranslatorViewModel get translatorService => _translatorViewModel;

  /// Toggle microphone mute state.
  /// When muted, no audio data is sent to the LT server.
  void toggleMute() {
    _isMuted = !_isMuted;
    if (_isMuted) {
      _translatorViewModel.pauseAudio();
    } else {
      _translatorViewModel.unpauseAudio();
    }
    debugPrint('ConversationViewModel: Muted: $_isMuted');
    notifyListeners();
  }

  /// Setup callbacks for the TranslatorViewModel
  void _setupTranslatorCallbacks() {
    _translatorViewModel.onTranscriptUpdated = (text) {
      // Just notify listeners - transcript is managed by TranslatorViewModel
      debugPrint('ConversationViewModel: Transcript updated: $text');
      notifyListeners();
    };

    _translatorViewModel.onStatusChanged = (status) {
      debugPrint('ConversationViewModel: Status changed: $status');
      notifyListeners();
    };

    _translatorViewModel.onPartnerSpeakingChanged = (isSpeaking) {
      debugPrint('ConversationViewModel: Partner speaking: $isSpeaking');
      notifyListeners();
    };
  }

  /// Set connection status.
  void setConnected(bool value) {
    if (_isConnected != value) {
      _isConnected = value;
      debugPrint('ConversationViewModel: Connected: $value');
      notifyListeners();
    }
  }

  /// Start conversation - initializes LT session.
  ///
  /// Call this when both users are in the room (RoomStatus.connected).
  Future<String?> startConversation({
    required User currentUser,
    required RoomData roomData,
    required bool isHost,
    required String partnerName,
  }) async {
    try {
      // Request microphone permission
      var status = await Permission.microphone.status;
      if (!status.isGranted) {
        status = await Permission.microphone.request();
        if (!status.isGranted) {
          debugPrint('ConversationViewModel: Microphone permission denied');
          return null;
        }
      }

      // Initialize LT Session
      _mySessionId = await _translatorViewModel.initializeTranslation(
        currentUser: currentUser,
        roomData: roomData,
        isHost: isHost,
      );

      debugPrint('ConversationViewModel: Session created: $_mySessionId');

      // Notify callback for Firebase update
      onSessionIdCreated?.call(_mySessionId!);

      _isTranslationActive = true;

      // Cache partner info for recording
      _cachedPartnerName = partnerName;
      _startTime = DateTime.now();
      _isRecordingSaved = false;

      // Check if both users allow recording
      final partner = isHost ? roomData.guest : roomData.host;
      _bothAllowRecording =
          currentUser.allowRecording && (partner?.allowRecording ?? false);
      debugPrint(
        'ConversationViewModel: Recording allowed by both: $_bothAllowRecording '
        '(me: ${currentUser.allowRecording}, partner: ${partner?.allowRecording})',
      );

      notifyListeners();
      return _mySessionId;
    } catch (e) {
      _hasTranslationError = true;
      debugPrint('ConversationViewModel: Error starting conversation: $e');
      return null;
    }
  }

  /// Start listening to partner's session for translations.
  Future<void> startListeningToPartner(
    String partnerSessionId,
    String? ltToken,
  ) async {
    if (_mySessionId == null) {
      debugPrint('ConversationViewModel: Cannot listen - no own session');
      return;
    }

    // Don't listen to own session
    if (partnerSessionId == _mySessionId) {
      debugPrint('ConversationViewModel: Partner session equals own session!');
      return;
    }

    // Prevent duplicate calls
    if (_isTranslationActive && _translatorViewModel.isTranslating) {
      debugPrint('ConversationViewModel: Already translating');
      return;
    }

    try {
      await _translatorViewModel.startTranslation(partnerSessionId, ltToken);
      await _startRecording();
      _isTranslationActive = true;
      notifyListeners();
    } catch (e) {
      _hasTranslationError = true;
      debugPrint('ConversationViewModel: Error starting translation: $e');
    }
  }

  /// Stop conversation and save recording.
  Future<void> stopConversation() async {
    try {
      await _translatorViewModel.stopTranslation();
      await _stopAndSaveRecording();
      _isTranslationActive = false;
      _mySessionId = null;
      notifyListeners();
    } catch (e) {
      debugPrint('ConversationViewModel: Error stopping conversation: $e');
    }
  }

  /// Append text to transcript - delegates to TranslatorViewModel.
  void appendTranscript(String text) {
    // This method is kept for compatibility but the actual grouping
    // is handled by TranslatorViewModel via onTextReceived callbacks
    debugPrint('ConversationViewModel: appendTranscript called: $text');
    notifyListeners();
  }

  /// Clear the transcript.
  void clearTranscript() {
    _translatorViewModel.clearTranscript();
    debugPrint('ConversationViewModel: Transcript cleared');
    notifyListeners();
  }

  /// Get the full transcript as a single string.
  String getFullTranscript() {
    return _translatorViewModel.transcript.join('\n');
  }

  /// Start conversation recording only if both users allow it.
  Future<void> _startRecording() async {
    if (_cachedPartnerName == null) return;
    if (!_bothAllowRecording) {
      debugPrint(
        'ConversationViewModel: Recording skipped - not both users allow recording',
      );
      return;
    }
    await _translatorViewModel.startConversationRecording();
  }

  /// Stop recording and save to storage.
  /// Only saves if both users allowed recording.
  Future<void> _stopAndSaveRecording() async {
    if (!_bothAllowRecording) {
      debugPrint(
        'ConversationViewModel: Recording not saved - not both users allow recording',
      );
      _startTime = null;
      _cachedPartnerName = null;
      return;
    }

    if (_isRecordingSaved || _startTime == null || _cachedPartnerName == null) {
      return;
    }

    try {
      final endTime = DateTime.now();
      final audioPath = await _translatorViewModel.stopConversationRecording();
      final String transcriptText = getFullTranscript();

      final recording = Recording(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: "$_kTitlePrefix $_cachedPartnerName",
        partnerName: _cachedPartnerName!,
        startTime: _startTime!,
        endTime: endTime,
        isFavourite: false,
        transcript: transcriptText,
        audioFilePath: audioPath ?? "",
      );

      await _recordingViewModel.addRecording(recording);
      _isRecordingSaved = true;

      // Reset cached values
      _startTime = null;
      _cachedPartnerName = null;
    } catch (e) {
      debugPrint('ConversationViewModel: Error saving recording: $e');
      _startTime = null;
      _cachedPartnerName = null;
      _isRecordingSaved = false;
    }
  }

  @override
  void dispose() {
    _translatorViewModel.dispose();
    super.dispose();
  }
}
