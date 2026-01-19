import 'package:flutter/foundation.dart';

import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/lt_connection.dart';

class TranslatorViewModel extends ChangeNotifier {
  final LTConnection _ltConnection;
  final EarableService _earableService;
  final AudioService _audioService;

  String _partialTranscript = '';
  String _finalTranscript = '';
  bool _isStreaming = false;

  TranslatorViewModel({
    required LTConnection ltConnection,
    required EarableService earableService,
    required AudioService audioService,
  })  : _ltConnection = ltConnection,
        _earableService = earableService,
        _audioService = audioService;

  //Getters for View
  String get partialTranscript => _partialTranscript;
  String get finalTranscript => _finalTranscript;
  bool get isStreaming => _isStreaming;

  LTConnection get ltConnection => _ltConnection;
  EarableService get earableService => _earableService;
  AudioService get audioService => _audioService;


  void startStreaming() {
    // TODO: _isStreaming = true;
    // TODO: _partialTranscript = '';
    // TODO: _finalTranscript = '';
    // TODO: _audioService.startRecordingOrStreaming(...)
    // TODO: _ltConnection.runSessionWithPrompt(...)
    // TODO: set listener to LT-Events -> updatePartial / commitFinal
    notifyListeners();
  }


  void stopStreaming() {
    // TODO: _isStreaming = false;
    // TODO: _audioService.stopRecording()
    // TODO: _ltConnection.endSession()
    notifyListeners();
  }


  void updatePartial(String text) {
    _partialTranscript = text;
    notifyListeners();
  }


  void commitFinal(String text) {
    // TODO: _finalTranscript += text
    // TODO: _partialTranscript = '';
    notifyListeners();
  }

}
