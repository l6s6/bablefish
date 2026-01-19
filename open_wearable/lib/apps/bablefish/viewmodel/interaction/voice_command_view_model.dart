import 'package:flutter/foundation.dart';

import 'package:open_wearable/apps/bablefish/services/audio_hardware/voice_command_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';

class VoiceCommandViewModel extends ChangeNotifier {
  final VoiceCommandService _voiceCommandService;
  final EarableService _earableService;
  final AudioService _audioService;

  String _lastCommand = '';
  bool _isListening = false;

  VoiceCommandViewModel({
    required VoiceCommandService voiceCommandService,
    required EarableService earableService,
    required AudioService audioService,
  })  : _voiceCommandService = voiceCommandService,
        _earableService = earableService,
        _audioService = audioService;

  //Getters for View
  VoiceCommandService get voiceCommandService => _voiceCommandService;
  EarableService get earableService => _earableService;
  AudioService get audioService => _audioService;

  String get lastCommand => _lastCommand;
  bool get isListening => _isListening;


  void startListening() {
    // TODO: _isListening = true;
    // TODO: Prepare microphone routing.
    // TODO: Call _voiceCommandService.listenOnce(...) or start stream-based listening.
    _isListening = true;
    notifyListeners();
  }


  void stopListening() {
    // TODO: Stop listening via _voiceCommandService.
    _isListening = false;
    notifyListeners();
  }

  void onCommandRecognized(String command) {
    // TODO: Normalize command (trim/lowercase/mapping synonyms).
    _lastCommand = command;
    notifyListeners();
  }


  void resetCommand() {
    _lastCommand = '';
    notifyListeners();
  }
}
