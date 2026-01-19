//This is just an really early first draft of the EarableService based on OpenEarable Flutter.
//I don't have a device to test right now, so this is mostly skeleton code / pseudocode.
//And I have no idea yet how to get the already established earable connection from the main App into here.


import 'dart:async';
import 'dart:typed_data';

import 'package:open_earable_flutter/open_earable_flutter.dart';

/// Service wrapper around the OpenEarable Flutter library.
///
/// Provides streams for button states / sensor data and (project-specific)
class EarableService {

  Wearable? _openEarable;
  bool _isMicStreaming = false;


  final StreamController<int> _buttonStateStream =
  StreamController<int>.broadcast();
  final StreamController<dynamic> _sensorStream =
  StreamController<dynamic>.broadcast();
  final StreamController<Uint8List> _micStream =
  StreamController<Uint8List>.broadcast();

  StreamSubscription<dynamic>? _buttonSub;
  final List<StreamSubscription<dynamic>> _sensorSubs = [];

  EarableService();

  //Getters
  bool get isMicStreaming => _isMicStreaming;

  //not in Entwurf
  Future<void> attachConnectedWearable(Wearable wearable) async {
    _openEarable = wearable;

    // TODO: integrate Button-Stream

    // TODO: integrate Sensor-Streams
  }


  Stream<int> listenToButtonStates() => _buttonStateStream.stream;

  Stream<dynamic> listenToSensors() => _sensorStream.stream;

  Stream<Uint8List> listenToMic() => _micStream.stream;


  Future<void> startMicStream() async {
    // TODO: implement mic-streaming.
    _isMicStreaming = true;
  }


  Future<void> stopMicStream() async {
    // TODO: end mic-streaming and clean up resources/subscriptions.
    _isMicStreaming = false;
  }


  void dispose() async {
    await _buttonSub?.cancel();
    for (final s in _sensorSubs) {
    await s.cancel();
    }
    await _buttonStateStream.close();
    await _sensorStream.close();
    await _micStream.close();
  }
}
