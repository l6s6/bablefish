import 'dart:async';
//import 'package:flutter_voice_commands/flutter_voice_commands.dart';

class VoiceCommandService {
  //final FlutterVoiceCommands _engine = FlutterVoiceCommands();

  bool _isInitialized = false;
  bool _isListening = false;

  // Constructor
  VoiceCommandService();

  // Optional getters (handy for debugging/tests).
  bool get isInitialized => _isInitialized;
  bool get isListening => _isListening;

  /// Initializes the voice command engine and checks permissions.
  Future<void> init() async {
    // TODO: Initialize engine (e.g., hasPermission / requestPermission / initialize).
    //await _engine.initialize();
    _isInitialized = true;
  }

  /// Listens for exactly one command and returns it, or `null` if cancelled/failed.
  Future<String?> listenOnce() async {
    // TODO: Implement with Completer + stop() after first result.
    return null;
  }

  /// Starts continuous listening.
  Future<void> startListening() async {
    // TODO: Start engine listening.
    _isListening = true;
  }

  /// Stops listening.
  Future<void> stopListening() async {
    //await _engine.stop();
    _isListening = false;
  }

  /// Releases resources.
  void dispose() {
    //_engine.dispose();
  }

}
