import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Service for audio recording, TTS playback and noise reduction (via noise gate).
class AudioService {
  // Attack/Release/Hold für glattere Übergänge (reduziert Knistern)
  static const int _attackThreshold = 60; // Höhere Schwelle zum Öffnen
  static const int _releaseThreshold = 40; // Niedrigere Schwelle zum Schließen
  static const int _holdSamples = 800; // ~50ms Hold bei 16kHz
  int _holdCounter = 0;

  // Attributes
  final AudioRecorder _recorder = AudioRecorder();
  final ja.AudioPlayer _ttsPlayer = ja.AudioPlayer();

  bool _isInitialized = false;
  bool _noiseSuppressionEnabled = false;

  // Hysteresis Gate State
  bool _wasVoice = false;

  // File Recording
  File? _pcmFile;
  IOSink? _pcmSink;
  String? _currentRecordingPath;
  bool _isRecording = false;

  // TTS playback queue
  final List<Uint8List> _ttsQueue = [];
  bool _isProcessingTtsQueue = false;
  double _ttsVolume = 0.8;

  // Callbacks
  Function(String)? onTtsPlaybackStarted;
  Function()? onTtsPlaybackCompleted;

  /// Returns whether noise suppression is currently enabled.
  bool get isNoiseSuppressionEnabled => _noiseSuppressionEnabled;
  bool get isInitialized => _isInitialized;
  double get ttsVolume => _ttsVolume;

  AudioService();

  //Methods

  /// Initialisiert Audio-Ressourcen und prüft Berechtigungen
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      // Configure TTS player for simultaneous recording + playback
      await _configureTtsAudioContext();

      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        debugPrint('⚠️ AudioService: No microphone permission');
        throw Exception('Microphone permission denied');
      }

      _isInitialized = true;
      debugPrint('✅ AudioService initialized with TTS+Recording support');
    } catch (e) {
      debugPrint('❌ AudioService init error: $e');
      rethrow;
    }
  }

  /// Configure TTS audio player to not interfere with microphone recording
  Future<void> _configureTtsAudioContext() async {
    try {
      // Configure AudioSession for simultaneous recording and playback
      final audioSession = await AudioSession.instance;
      await audioSession.configure(AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.mixWithOthers |
                AVAudioSessionCategoryOptions.allowBluetooth,
        avAudioSessionMode: AVAudioSessionMode.spokenAudio,
        avAudioSessionRouteSharingPolicy:
            AVAudioSessionRouteSharingPolicy.defaultPolicy,
        androidAudioAttributes: const AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          flags: AndroidAudioFlags.none,
          usage:
              AndroidAudioUsage.media, // Changed to media for headphone routing
        ),
        androidAudioFocusGainType:
            AndroidAudioFocusGainType.gainTransientMayDuck,
        androidWillPauseWhenDucked: false,
      ));

      debugPrint(
          '✅ AudioService: TTS AudioContext configured for headphone output with simultaneous recording');
    } catch (e) {
      debugPrint('⚠️ AudioService: Failed to configure AudioContext: $e');
      // Continue without specific configuration - better than failing completely
    }
  }

  /// Startet eine lokale Aufnahme in eine Datei
  ///
  /// [path]: Dateipfad für die Aufnahme
  /// [selectedDevice]: Optional spezifisches Mikrofon auswählen
  Future<void> startRecording(
      {required String path, InputDevice? selectedDevice}) async {
    if (!_isInitialized) await init();

    try {
      await _recorder.start(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          device: selectedDevice,
        ),
        path: path,
      );
      debugPrint('🎤 Recording started: $path');
    } catch (e) {
      debugPrint('❌ Start recording error: $e');
      rethrow;
    }
  }

  /// Stops the recording and returns the recorded file path (if available).
  Future<String?> stopRecording() async {
    try {
      final path = await _recorder.stop();
      debugPrint('⏹️ Recording stopped: $path');
      return path;
    } catch (e) {
      debugPrint('❌ Stop recording error: $e');
      return null;
    }
  }

  /// Aktiviert/Deaktiviert die Audio-Vorverarbeitung (Hysteresis Gate)
  Future<void> setNoiseSuppression({required bool enabled}) async {
    _noiseSuppressionEnabled = enabled;
    _resetHysteresisGate();
    debugPrint('🎚️ Noise suppression (Hysteresis): ${enabled ? "ON" : "OFF"}');
  }

  // ============ TTS Playback Methods ============

  /// Set TTS playback volume (0.0 - 1.0).
  void setTtsVolume(double volume) {
    _ttsVolume = volume.clamp(0.0, 1.0);
    _ttsPlayer.setVolume(_ttsVolume);
    debugPrint("🔊 AudioService: TTS volume set to $_ttsVolume");
  }

  /// Set TTS playback volume (0-100 scale).
  void setTtsVolumePercent(int volumePercent) {
    setTtsVolume(volumePercent / 100.0);
  }

  /// Queue TTS audio for playback.
  Future<void> playTtsAudio(Uint8List audioData) async {
    _ttsQueue.add(audioData);
    debugPrint("🎵 AudioService: Queued TTS audio (${audioData.length} bytes)");

    if (!_isProcessingTtsQueue) {
      _processTtsQueue();
    }
  }

  /// Process the TTS audio queue.
  Future<void> _processTtsQueue() async {
    if (_isProcessingTtsQueue) return;
    _isProcessingTtsQueue = true;

    debugPrint("🎵 AudioService: Processing ${_ttsQueue.length} TTS items");

    while (_ttsQueue.isNotEmpty) {
      final bytes = _ttsQueue.removeAt(0);

      try {
        await _ttsPlayer.stop();

        // Ensure TTS goes to headphones if available
        await _ensureHeadphoneRouting();

        await _ttsPlayer.setVolume(_ttsVolume);

        // Save to temp file for playback
        final tempDir = await getTemporaryDirectory();
        final tempFile = File(
          '${tempDir.path}/tts_audio_${DateTime.now().millisecondsSinceEpoch}.wav',
        );

        debugPrint(
            "💾 AudioService: Saving TTS to temp file: ${tempFile.path}");
        await tempFile.writeAsBytes(bytes);

        debugPrint("▶️ AudioService: Playing TTS audio via headphones...");
        onTtsPlaybackStarted?.call(tempFile.path);

        await _ttsPlayer.setFilePath(tempFile.path);
        await _ttsPlayer.play();

        // Wait for completion
        await _ttsPlayer.playerStateStream
            .firstWhere(
          (state) => state.processingState == ja.ProcessingState.completed,
        )
            .timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            debugPrint("⏱️ AudioService: TTS playback timeout");
            return _ttsPlayer.playerState;
          },
        );

        debugPrint("✅ AudioService: TTS playback completed");
        onTtsPlaybackCompleted?.call();

        // Cleanup temp file
        try {
          await tempFile.delete();
          debugPrint("🗑️ AudioService: Temp file deleted");
        } catch (e) {
          // Ignore cleanup errors
        }

        // Small pause between items
        await Future.delayed(const Duration(milliseconds: 100));
      } catch (e) {
        debugPrint("❌ AudioService: TTS playback error: $e");
      }
    }

    _isProcessingTtsQueue = false;
    debugPrint("✅ AudioService: TTS queue finished");
  }

  /// Ensures TTS audio is routed to headphones when available
  Future<void> _ensureHeadphoneRouting() async {
    try {
      final audioSession = await AudioSession.instance;

      // Activate the session to ensure proper routing to headphones
      await audioSession.setActive(true);

      debugPrint(
          "🎧 AudioService: Audio session activated for headphone routing");
    } catch (e) {
      debugPrint('⚠️ AudioService: Failed to configure headphone routing: $e');
    }
  }

  /// Stop TTS playback and clear queue.
  Future<void> stopTtsPlayback() async {
    _ttsQueue.clear();
    await _ttsPlayer.stop();
    _isProcessingTtsQueue = false;
    debugPrint("🛑 AudioService: TTS playback stopped");
  }

  /// Releases audio resources.
  void dispose() {
    _ttsQueue.clear();
    _ttsPlayer.dispose();

    _recorder.dispose();
    _pcmSink?.close();
    debugPrint('🗑️ AudioService disposed');
  }

  //EXTENDED METHODS (für LT-Integration, nicht im Entwurf)

  /// Wendet Noise Reduction auf Audio-Chunk an (Hysteresis Gate)
  ///
  /// Wird von LectureTranslatorService verwendet für Echtzeit-Processing.
  /// Falls Noise Suppression deaktiviert, wird unverändert zurückgegeben.
  Uint8List noiseReduce(Uint8List audioChunk) {
    if (!_noiseSuppressionEnabled) {
      return audioChunk;
    }

    return _hysteresisGate(audioChunk);
  }

  /// Startet File Recording (PCM) - für parallele Aufnahme während LT-Session
  Future<void> startFileRecording() async {
    if (_isRecording) {
      debugPrint('⚠️ Recording already active');
      return;
    }

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-')
        .substring(0, 19);

    final directory = await getApplicationDocumentsDirectory();
    _currentRecordingPath =
        '${directory.path}/recording_${timestamp}_clean.pcm';

    try {
      _pcmFile = File(_currentRecordingPath!);
      _pcmSink = _pcmFile!.openWrite();
      _isRecording = true;
      debugPrint('💾 Recording to: $_currentRecordingPath');
    } catch (e) {
      debugPrint('❌ File Recording Error: $e');
      _currentRecordingPath = null;
    }
  }

  /// Schreibt noise-reduced Chunk in Datei
  void writeChunk(Uint8List cleanChunk) {
    if (_isRecording && _pcmSink != null) {
      _pcmSink!.add(cleanChunk);
    }
  }

  /// Stoppt File Recording und konvertiert PCM zu WAV
  Future<String?> stopFileRecording() async {
    if (!_isRecording || _pcmSink == null || _currentRecordingPath == null) {
      return null;
    }

    _isRecording = false;

    // Schließe PCM File
    await _pcmSink!.flush();
    await _pcmSink!.close();
    _pcmSink = null;

    debugPrint('✅ PCM saved: ${_currentRecordingPath!.split('/').last}');

    // Konvertiere PCM zu WAV
    try {
      final pcmData = await _pcmFile!.readAsBytes();
      final wavData = _addWavHeader(pcmData, 16000);

      final wavPath = _currentRecordingPath!.replaceAll('.pcm', '.wav');
      await File(wavPath).writeAsBytes(wavData);

      // Lösche PCM
      await _pcmFile?.delete();

      debugPrint('✅ WAV saved: ${wavPath.split('/').last}');
      _currentRecordingPath = wavPath;
      return wavPath;
    } catch (e) {
      debugPrint('❌ WAV Conversion Error: $e');
      return null;
    }
  }

  /// Listet alle gespeicherten Aufnahmen
  Future<List<String>> listRecordings() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .whereType<File>()
          .where((f) =>
              f.path.contains('recording') &&
              (f.path.endsWith('.wav') || f.path.endsWith('.mp3')))
          .map((f) => f.path)
          .toList();

      files.sort((a, b) => b.compareTo(a)); // Neueste zuerst
      return files;
    } catch (e) {
      debugPrint('❌ List recordings error: $e');
      return [];
    }
  }

  /// Cleanup alte Aufnahmen (behalte nur letzte N)
  Future<void> cleanOldRecordings({int keepLastN = 10}) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .whereType<File>()
          .where((f) =>
              f.path.contains('recording') &&
              (f.path.endsWith('.wav') || f.path.endsWith('.mp3')))
          .toList();

      if (files.length > keepLastN) {
        files.sort(
            (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));

        for (var i = keepLastN; i < files.length; i++) {
          final filename = files[i].path.split('/').last;
          await files[i].delete();
          debugPrint('🗑️ Deleted: $filename');
        }

        debugPrint('🧹 Cleaned ${files.length - keepLastN} old recordings');
      }
    } catch (e) {
      debugPrint('❌ Cleanup error: $e');
    }
  }

  //

  /// Reset Hysteresis Gate State
  void _resetHysteresisGate() {
    _wasVoice = false;
    _holdCounter = 0;
  }

  /// Hysteresis Gate mit Attack/Release/Hold
  ///
  /// Zwei Schwellen vermeiden "Flattern":
  /// - Attack Threshold (60): Höhere Schwelle zum Öffnen des Gates
  /// - Release Threshold (40): Niedrigere Schwelle zum Schließen
  /// - Hold: Gate bleibt kurz offen nach Ende der Sprache
  ///
  /// Dies reduziert Knistern/Knacksen erheblich.
  Uint8List _hysteresisGate(Uint8List audioChunk) {
    final samples = Int16List.view(audioChunk.buffer);

    // Berechne RMS (Root Mean Square) als Lautstärke-Indikator
    double sumSquares = 0;
    for (int i = 0; i < samples.length; i++) {
      sumSquares += samples[i] * samples[i];
    }
    final rms = sqrt(sumSquares / samples.length);

    // Bestimme aktuelle Schwelle (Attack oder Release)
    final threshold = _wasVoice ? _releaseThreshold : _attackThreshold;

    // Gate-Logik
    if (rms >= threshold) {
      // Sprache erkannt → Gate öffnen
      _wasVoice = true;
      _holdCounter = _holdSamples; // Reset Hold Counter
      debugPrint(
          '🔊 Hysteresis: Voice ON (RMS: ${rms.toInt()}, threshold: $threshold)');
      return audioChunk;
    } else if (_wasVoice) {
      // Hold-Phase: Gate bleibt noch kurz offen
      if (_holdCounter > 0) {
        _holdCounter -= samples.length;
        debugPrint('⏳ Hysteresis: Hold (${_holdCounter} samples left)');
        return audioChunk;
      } else {
        // Hold abgelaufen → Gate schließen
        debugPrint(
            '🔇 Hysteresis: Voice OFF (RMS: ${rms.toInt()}, threshold: $threshold)');
        _wasVoice = false;
      }
    }

    // Gate geschlossen → Mute
    for (int i = 0; i < samples.length; i++) {
      samples[i] = 0;
    }
    return audioChunk;
  }

  /// Fügt WAV Header zu PCM Daten hinzu
  Uint8List _addWavHeader(Uint8List pcmData, int sampleRate) {
    final int dataSize = pcmData.length;
    final int fileSize = dataSize + 36;

    final header = ByteData(44);

    // RIFF Header
    header.setUint8(0, 0x52); // 'R'
    header.setUint8(1, 0x49); // 'I'
    header.setUint8(2, 0x46); // 'F'
    header.setUint8(3, 0x46); // 'F'
    header.setUint32(4, fileSize, Endian.little);

    // WAVE
    header.setUint8(8, 0x57); // 'W'
    header.setUint8(9, 0x41); // 'A'
    header.setUint8(10, 0x56); // 'V'
    header.setUint8(11, 0x45); // 'E'

    // fmt chunk
    header.setUint8(12, 0x66); // 'f'
    header.setUint8(13, 0x6D); // 'm'
    header.setUint8(14, 0x74); // 't'
    header.setUint8(15, 0x20); // ' '
    header.setUint32(16, 16, Endian.little); // fmt chunk size
    header.setUint16(20, 1, Endian.little); // PCM format
    header.setUint16(22, 1, Endian.little); // Mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    header.setUint16(32, 2, Endian.little); // Block align
    header.setUint16(34, 16, Endian.little); // Bits per sample

    // data chunk
    header.setUint8(36, 0x64); // 'd'
    header.setUint8(37, 0x61); // 'a'
    header.setUint8(38, 0x74); // 't'
    header.setUint8(39, 0x61); // 'a'
    header.setUint32(40, dataSize, Endian.little);

    final wav = Uint8List(44 + dataSize);
    wav.setRange(0, 44, header.buffer.asUint8List());
    wav.setRange(44, 44 + dataSize, pcmData);

    return wav;
  }
}
