import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/translator_service.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/translator_status.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation/conversation_view_model.dart';

/// ViewModel for managing translation functionality.
///
/// Coordinates:
/// - TranslatorService for LT connection
/// - AudioService for TTS playback
/// - ConversationViewModel for transcript
class TranslatorViewModel extends ChangeNotifier {
  final TranslatorService _translatorService;
  final AudioService _audioService;
  final ConversationViewModel _conversationViewModel;

  Timer? _partnerSpeakingTimer;

  TranslatorViewModel({
    required TranslatorService translatorService,
    required AudioService audioService,
    required ConversationViewModel conversationViewModel,
  })  : _translatorService = translatorService,
        _audioService = audioService,
        _conversationViewModel = conversationViewModel {
    _setupCallbacks();
  }

  // Getters
  TranslatorStatus get status => _translatorService.status;
  bool get isTranslating => _translatorService.isTranslating;
  String? get mySessionId => _translatorService.mySessionId;
  String? get partnerSessionId => _translatorService.partnerSessionId;
  bool get isPartnerSpeaking => _conversationViewModel.isPartnerSpeaking;
  List<String> get transcript => _conversationViewModel.transcript;

  // Expose services for direct access if needed
  TranslatorService get translatorService => _translatorService;
  AudioService get audioService => _audioService;
  ConversationViewModel get conversationViewModel => _conversationViewModel;

  /// Setup callbacks to connect services.
  void _setupCallbacks() {
    // Callback for user's ASR output
    _translatorService.onOwnAsrReceived = (text) {
      _conversationViewModel.addUserMessage(text);
    };

    // Callback for partner's translated output
    _translatorService.onPartnerMtReceived = (text) {
      _conversationViewModel.addPartnerMessage(text);
    };

    // Callback for TTS audio
    _translatorService.onTtsAudioReceived = (audioData) {
      _audioService.playTtsAudio(audioData);
    };

    // Callback for partner speaking activity
    _translatorService.onPartnerSpeakingChanged = (isSpeaking) {
      _handlePartnerSpeaking(isSpeaking);
    };

    // Callback for status changes
    _translatorService.onStatusChanged = (status) {
      debugPrint(
          "📊 TranslatorViewModel: Status changed: ${status.displayName}");
      notifyListeners();
    };
  }

  /// Handle partner speaking activity with auto-reset timer.
  void _handlePartnerSpeaking(bool isSpeaking) {
    _partnerSpeakingTimer?.cancel();

    if (isSpeaking) {
      _conversationViewModel.setPartnerSpeaking(true);

      // Auto-reset after 1.5 seconds of no activity
      _partnerSpeakingTimer = Timer(const Duration(milliseconds: 1500), () {
        _conversationViewModel.setPartnerSpeaking(false);
      });
    } else {
      _conversationViewModel.setPartnerSpeaking(false);
    }

    notifyListeners();
  }

  /// Initialize translation session.
  Future<String> initializeTranslation({
    required User currentUser,
    required RoomData roomData,
    required bool isHost,
  }) async {
    return await _translatorService.initializeTranslation(
      currentUser: currentUser,
      roomData: roomData,
      isHost: isHost,
    );
  }

  /// Start translation with partner's session ID.
  Future<void> startTranslation(String partnerSessionId) async {
    _conversationViewModel.setConnected(true);
    await _translatorService.startTranslation(partnerSessionId);
    notifyListeners();
  }

  /// Stop translation session.
  Future<void> stopTranslation() async {
    _conversationViewModel.setConnected(false);
    await _audioService.stopTtsPlayback();
    await _translatorService.stopTranslation();
    notifyListeners();
  }

  /// Pause audio (mute).
  void pauseAudio() {
    _translatorService.pauseAudio();
    notifyListeners();
  }

  /// Resume audio (unmute).
  void unpauseAudio() {
    _translatorService.unpauseAudio();
    notifyListeners();
  }

  /// Set TTS volume (0-100).
  void setTtsVolume(int volumePercent) {
    _audioService.setTtsVolumePercent(volumePercent);
  }

  /// Clear the conversation transcript.
  void clearTranscript() {
    _conversationViewModel.clearTranscript();
  }

  @override
  void dispose() {
    _partnerSpeakingTimer?.cancel();
    super.dispose();
  }
}
