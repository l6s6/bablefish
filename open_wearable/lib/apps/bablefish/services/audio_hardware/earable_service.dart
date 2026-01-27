//This is just an really early first draft of the EarableService based on OpenEarable Flutter.
//I don't have a device to test right now, so this is mostly skeleton code / pseudocode.

import 'dart:async';
import 'dart:typed_data';

import 'package:open_earable_flutter/open_earable_flutter.dart';

/// Service wrapper around the OpenEarable Flutter library.
///
/// Provides streams for button states / sensor data and (project-specific)
class EarableService {
  Wearable? _openEarable;

  bool _isMicStreaming = false;
  bool get isMicStreaming => _isMicStreaming;

  final StreamController<Uint8List> _micStream =
      StreamController<Uint8List>.broadcast();
  Stream<Uint8List> listenToMicStream() => _micStream.stream;

  final StreamController<int> _buttonStateStream =
      StreamController<int>.broadcast();
  final StreamController<dynamic> _sensorStream =
      StreamController<dynamic>.broadcast();

  StreamSubscription<dynamic>? _buttonSub;
  final List<StreamSubscription<dynamic>> _sensorSubs = [];
  StreamSubscription? _micSub;

  EarableService();

  void connectTo(Wearable wearable) {
    _openEarable = wearable;
  }

  Stream<int> listenToButtonStates() => _buttonStateStream.stream;

  Stream<dynamic> listenToSensors() => _sensorStream.stream;

  dynamic _pickBestConfigValue(
    SensorConfiguration cfg, {
    required int targetSampleRate,
  }) {
    // Generic strategy:
    // - If SensorFrequencyConfiguration, pick the value with frequency closest to targetSampleRate
    // - Otherwise, pick the first non-off value
    if (cfg is SensorFrequencyConfiguration) {
      final values = cfg.values;
      if (values.isEmpty) return null;

      double? freqOf(dynamic v) {
        // SensorFrequencyConfigurationValue has .frequency normally,
        // we get dynamic to be safe in case of custom implementations.
        try {
          final frequency = (v as dynamic).frequency;
          if (frequency is num) return frequency.toDouble();
        } catch (_) {}
        try {
          final frequency = (v as dynamic).value;
          if (frequency is num) return frequency.toDouble();
        } catch (_) {}
        return null;
      }

      dynamic best;
      double bestDiff = double.infinity;

      for (final v in values) {
        if (cfg.offValue != null && v == cfg.offValue) continue;
        final frequency = freqOf(v);
        if (frequency == null) continue;
        final diff = (frequency - targetSampleRate).abs();
        if (diff < bestDiff) {
          bestDiff = diff;
          best = v;
        }
      }

      return best ?? _firstNonOff(cfg);
    }

    return _firstNonOff(cfg);
  }

  dynamic _firstNonOff(SensorConfiguration cfg) {
    if (cfg.values.isEmpty) return null;
    if (cfg.offValue == null) return cfg.values.first;
    return cfg.values
        .firstWhere((v) => v != cfg.offValue, orElse: () => cfg.values.first);
  }

  Future<void> startMicStream({int sampleRate = 16000}) async {
    final wearable = _openEarable;
    if (wearable == null) {
      throw StateError("No connected Wearable attached to EarableService.");
    }

    final sensorManager = wearable.getCapability<SensorManager>();

    if (sensorManager == null) {
      throw StateError(
        "No connected WearableManager attached to EarableService.",
      );
    }
    if (_isMicStreaming) return;

    //find mic-sensor by name
    final micSensor = sensorManager.sensors.firstWhere(
      (s) => s.sensorName.toLowerCase().contains('mic'),
      orElse: () => throw StateError(
        "Mic sensor not found. Available sensors: "
        "${sensorManager.sensors.map((s) => s.sensorName).join(', ')}",
      ),
    );

    //configure mic-sensor for streaming
    for (final cfg in micSensor.relatedConfigurations) {
      final valueToSet =
          _pickBestConfigValue(cfg, targetSampleRate: sampleRate);
      if (valueToSet != null) {
        cfg.setConfiguration(valueToSet);
      }
    }

    //subscribe to mic-sensor stream and convert data to Uint8List
    _micSub = micSensor.sensorStream.listen((sv) {
      Uint8List? bytes;

      if (sv is SensorIntValue) {
        final values = sv.values;
        final looksLikePcm16 = values.any((v) => v < 0 || v > 255);
        if (looksLikePcm16) {
          final i16 = Int16List.fromList(
            values.map((e) => e.clamp(-32768, 32767)).toList(),
          );
          bytes = i16.buffer.asUint8List();
        } else {
          bytes = Uint8List.fromList(values);
        }
      } else if (sv is SensorDoubleValue) {
        final f32 = Float32List.fromList(sv.values);
        bytes = f32.buffer.asUint8List();
      } else {
        // Unknown sensor value type - ignore
        return;
      }
      if (bytes.isNotEmpty) {
        _micStream.add(bytes);
      }
    });

    _isMicStreaming = true;
  }

  Future<void> stopMicStream() async {
    if (!_isMicStreaming) return;
    await _micSub?.cancel();
    _micSub = null;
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
