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

  /// Start voice command listening with UI sound feedback
  Future<void> startListening() async {
    if (_isListening) {
      debugPrint('VoiceCommandViewModel: Already listening');
      return;
    }

    try {
      // Play activation sound using generalized UI sound method
      await _playVoiceCommandStartSound();

      _isListening = true;
      notifyListeners();

      // TODO: Prepare microphone routing.
      // TODO: Call _voiceCommandService.listenOnce(...) or start stream-based listening.

      debugPrint('VoiceCommandViewModel: Voice command listening started with UI sound');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error starting voice command: $e');
    }
  }

  /// Stop voice command listening
  Future<void> stopListening() async {
    if (!_isListening) return;

    try {
      // TODO: Stop listening via _voiceCommandService.
      _isListening = false;
      notifyListeners();

      debugPrint('VoiceCommandViewModel: Voice command listening stopped');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error stopping voice command: $e');
    }
  }

  /// Called when a voice command is successfully recognized
  Future<void> onCommandRecognized(String command) async {
    try {
      // Play reverse sound for completion using generalized UI sound method
      await _playVoiceCommandStartSound();

      // TODO: Normalize command (trim/lowercase/mapping synonyms).
      _lastCommand = command;
      _isListening = false;
      notifyListeners();

      debugPrint('VoiceCommandViewModel: Command recognized: $command');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error in command recognition: $e');
    }
  }

  /// Called when voice command listening times out
  Future<void> onVoiceCommandTimeout() async {
    try {
      // Play reverse sound for timeout using generalized UI sound method
      await _playVoiceCommandEndSound();

      _isListening = false;
      notifyListeners();

      debugPrint('VoiceCommandViewModel: Voice command timed out');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error handling timeout: $e');
    }
  }

  Future<void> _playVoiceCommandStartSound() async {
    try {
      await _audioService.playUiSound(
        'assets/sounds/voice_command_sound.mp3',
        soundName: 'Voice Command Activation',
      );
      debugPrint('VoiceCommandViewModel: Played voice command start sound');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error playing start sound: $e');
    }
  }

  Future<void> _playVoiceCommandEndSound() async {
    try {
      await _audioService.playUiSoundReverse(
        'assets/sounds/voice_command_sound.mp3',
        soundName: 'Voice Command Completion',
      );
      debugPrint('VoiceCommandViewModel: Played voice command end sound');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error playing end sound: $e');
    }
  }


  void resetCommand() {
    _lastCommand = '';
    notifyListeners();
  }
}
