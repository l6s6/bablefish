import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/voice_commands.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/voice_command_service.dart';

/// ViewModel for handling gesture-triggered voice commands.
///
/// Manages a two-step voice flow:
/// - Captures an initial command (e.g. create room, join room).
/// - If needed, captures a follow-up slot (room code) after an audio cue.
///
/// Exposes state for the UI via [isListening], [isWaitingForRoomCode] and
/// [lastCommand], and triggers room actions through [onCreateRoom] and
/// [onJoinRoom].
class VoiceCommandViewModel extends ChangeNotifier {
  // Used for both initial command and follow-up (room code) capture.
  static const Duration _kVoiceInputWindow = Duration(seconds: 15);

  static const String _kVoiceCommandStartSoundPath =
      "lib/apps/bablefish/assets/sounds/voice_command_start_sound.mp3";
  static const String _kVoiceCommandEndSoundPath =
      "lib/apps/bablefish/assets/sounds/voice_command_end_sound.mp3";

  final VoiceCommandService _voiceCommandService;
  final EarableService _earableService;
  final AudioService _audioService;

  String _lastCommand = '';
  bool _isListening = false;
  bool _isWaitingForRoomCode = false;

  // Callbacks for room operations
  Function()? onCreateRoom;
  Function(String roomCode)? onJoinRoom;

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
  bool get isWaitingForRoomCode => _isWaitingForRoomCode;

  /// Set callbacks for room operations
  void setRoomOperationCallbacks({
    Function()? createRoom,
    Function(String roomCode)? joinRoom,
  }) {
    onCreateRoom = createRoom;
    onJoinRoom = joinRoom;
  }

  /// Start voice command listening with UI sound feedback
  Future<void> startListening() async {
    if (_isListening || _isWaitingForRoomCode) {
      debugPrint(
        'VoiceCommandViewModel: Already listening or waiting for room code',
      );
      return;
    }

    try {
      // Play activation sound immediately
      await _playVoiceCommandStartSound();

      _isListening = true;
      notifyListeners();

      // Listen for voice commands (create room, join room)
      final keyword = await _voiceCommandService.listenForVoiceCommand(
        maxTimeout: _kVoiceInputWindow,
      );

      _isListening = false;

      if (keyword != null) {
        _lastCommand = keyword;
        await _handleVoiceCommand(keyword);
      } else {
        // Play timeout sound
        await _playVoiceCommandEndSound();
        debugPrint('VoiceCommandViewModel: No voice command recognized');
      }

      notifyListeners();
      debugPrint('VoiceCommandViewModel: Voice command listening completed');
    } catch (e) {
      _isListening = false;
      notifyListeners();
      debugPrint('VoiceCommandViewModel: Error starting voice command: $e');
    }
  }

  /// Handle recognized voice command
  Future<void> _handleVoiceCommand(String keyword) async {
    final voiceCommand = _voiceCommandService.voiceCommandFromKeyword(keyword);

    if (voiceCommand == null) {
      debugPrint('VoiceCommandViewModel: Unknown voice command: $keyword');
      await _playVoiceCommandEndSound();
      return;
    }

    switch (voiceCommand) {
      case VoiceCommands.createRoom:
        debugPrint('VoiceCommandViewModel: Create room command detected');
        await _playVoiceCommandEndSound();

        // Execute create room callback
        if (onCreateRoom != null) {
          onCreateRoom!();
        } else {
          debugPrint('VoiceCommandViewModel: No create room callback set');
        }
        break;

      case VoiceCommands.joinRoom:
        debugPrint('VoiceCommandViewModel: Join room command detected');
        await _playVoiceCommandEndSound();

        // Now listen for room code
        await _listenForRoomCode();
        break;
    }
  }

  /// Listen for room code after "join room" command
  Future<void> _listenForRoomCode() async {
    try {
      _isWaitingForRoomCode = true;
      notifyListeners();

      debugPrint('VoiceCommandViewModel: Waiting for room code...');

      // Play sound immediately to indicate waiting for room code
      await _playVoiceCommandStartSound();

      // Listen specifically for room codes
      final roomCodeKeyword = await _voiceCommandService.listenForRoomCode(
        maxTimeout: _kVoiceInputWindow,
      );

      _isWaitingForRoomCode = false;

      if (roomCodeKeyword != null) {
        final roomCode =
            _voiceCommandService.roomCodeFromKeyword(roomCodeKeyword);

        if (roomCode != null) {
          debugPrint(
            'VoiceCommandViewModel: Room code detected: ${roomCode.name}',
          );
          await _playVoiceCommandEndSound();

          // Execute join room callback
          if (onJoinRoom != null) {
            onJoinRoom!(roomCode.name);
          } else {
            debugPrint('VoiceCommandViewModel: No join room callback set');
          }
        } else {
          debugPrint(
            'VoiceCommandViewModel: Invalid room code: $roomCodeKeyword',
          );
          await _playVoiceCommandEndSound();
        }
      } else {
        debugPrint('VoiceCommandViewModel: No room code recognized');
        await _playVoiceCommandEndSound();
      }

      notifyListeners();
    } catch (e) {
      _isWaitingForRoomCode = false;
      notifyListeners();
      debugPrint('VoiceCommandViewModel: Error listening for room code: $e');
    }
  }

  /// Stop voice command listening
  Future<void> stopListening() async {
    if (!_isListening && !_isWaitingForRoomCode) return;

    try {
      await _voiceCommandService.cancelListening();
      debugPrint('VoiceCommandViewModel: Voice command listening stopped');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error stopping voice command: $e');
    } finally {
      // Ensure we reset state even if cancellation fails
      _isListening = false;
      _isWaitingForRoomCode = false;
      notifyListeners();
    }
  }

  /// Called when voice command listening times out
  Future<void> onVoiceCommandTimeout() async {
    try {
      // Play reverse sound for timeout using generalized UI sound method
      await _playVoiceCommandEndSound();

      _isListening = false;
      _isWaitingForRoomCode = false;
      notifyListeners();

      debugPrint('VoiceCommandViewModel: Voice command timed out');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error handling timeout: $e');
    }
  }

  Future<void> _playVoiceCommandStartSound() async {
    try {
      await _audioService.playUiSound(_kVoiceCommandStartSoundPath);
      debugPrint('VoiceCommandViewModel: Played voice command start sound');
    } catch (e) {
      debugPrint('VoiceCommandViewModel: Error playing start sound: $e');
    }
  }

  Future<void> _playVoiceCommandEndSound() async {
    try {
      await _audioService.playUiSound(_kVoiceCommandEndSoundPath);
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
