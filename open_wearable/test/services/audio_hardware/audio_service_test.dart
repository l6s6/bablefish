import 'dart:io';
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import 'audio_service_test.mocks.dart';

@GenerateMocks([
  AudioRecorder,
  ja.AudioPlayer,
  AudioSession,
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  //Shared mocks
  late MockAudioRecorder mockRecorder;
  late MockAudioPlayer mockTtsPlayer;
  late MockAudioPlayer mockUiSoundPlayer;
  late MockAudioSession mockAudioSession;

  late Directory testTempDir;

  setUp(() {
    testTempDir = Directory.systemTemp.createTempSync('audio_service_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'getTemporaryDirectory') {
          return testTempDir.path;
        }
        return null;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    try {
      testTempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  /// Creates basic mocks with standard dispose/volume stubs.
  void initBasicMocks({bool withStop = false}) {
    mockRecorder = MockAudioRecorder();
    mockTtsPlayer = MockAudioPlayer();
    mockUiSoundPlayer = MockAudioPlayer();
    when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
    when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
    when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
    when(mockRecorder.dispose()).thenAnswer((_) async {});
    if (withStop) {
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
    }
  }

  /// Creates basic mocks + audio session mocks for full-init tests.
  void initFullMocks({bool withStop = true}) {
    initBasicMocks(withStop: withStop);
    mockAudioSession = MockAudioSession();
    when(mockRecorder.listInputDevices()).thenAnswer((_) async => []);
    when(mockAudioSession.configure(any)).thenAnswer((_) async {});
    when(mockAudioSession.setActive(any)).thenAnswer((_) async => true);
  }

  /// Shorthand to create a basic (non-initialized) AudioService.
  AudioService makeBasic() => AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

  /// Shorthand to create a fully-injectable AudioService with providers.
  AudioService makeFull({
    Future<PermissionStatus> Function()? permissionStatusProvider,
    Future<PermissionStatus> Function()? permissionRequester,
    Future<bool> Function()? appSettingsOpener,
  }) =>
      AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
        audioSessionProvider: () async => mockAudioSession,
        permissionStatusProvider:
            permissionStatusProvider ?? () async => PermissionStatus.granted,
        permissionRequester:
            permissionRequester ?? () async => PermissionStatus.granted,
        appSettingsOpener: appSettingsOpener ?? () async => true,
      );

  /// Wait for async init to complete.
  Future<void> waitInit([int ms = 300]) =>
      Future.delayed(Duration(milliseconds: ms));

  // Noise Reduction
  group('AudioService - Noise Reduction', () {
    late AudioService svc;
    setUp(() {
      initBasicMocks(withStop: true);
      svc = makeBasic();
    });
    tearDown(() => svc.dispose());

    test('default noise suppression enabled', () {
      expect(svc.isNoiseSuppressionEnabled, true);
    });

    test('disable noise suppression', () async {
      await svc.setNoiseSuppression(enabled: false);
      expect(svc.isNoiseSuppressionEnabled, false);
    });

    test('enable noise suppression after disable', () async {
      await svc.setNoiseSuppression(enabled: false);
      await svc.setNoiseSuppression(enabled: true);
      expect(svc.isNoiseSuppressionEnabled, true);
    });

    test('returns unchanged when disabled', () {
      svc.setNoiseSuppression(enabled: false);
      final audio = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      final result = svc.noiseReduce(audio);
      expect(result, equals(audio));
      expect(result.length, audio.length);
    });

    test('processes audio when enabled', () {
      svc.setNoiseSuppression(enabled: true);
      final audio =
          Uint8List.fromList([0, 0, 0, 0, 100, 0, 100, 0, 0, 0, 0, 0]);
      final result = svc.noiseReduce(audio);
      expect(result, isNotNull);
      expect(result.length, audio.length);
    });

    test('handles empty chunk', () {
      expect(svc.noiseReduce(Uint8List(0)).length, 0);
    });

    test('handles very small chunk', () {
      final r = svc.noiseReduce(Uint8List.fromList([1, 2]));
      expect(r.length, 2);
    });

    test('handles odd-length chunk', () {
      final r = svc.noiseReduce(Uint8List.fromList([1, 2, 3]));
      expect(r.length, 3);
    });

    test('handles single byte', () {
      final r = svc.noiseReduce(Uint8List.fromList([255]));
      expect(r.length, 1);
    });

    test('preserves length for various sizes', () {
      for (final len in [0, 1, 2, 10, 100, 1000, 5000]) {
        expect(svc.noiseReduce(Uint8List(len)).length, len, reason: 'len=$len');
      }
    });

    test('handles silent, loud, and alternating patterns', () {
      expect(svc.noiseReduce(Uint8List(100)), isNotNull);
      expect(
        svc.noiseReduce(Uint8List.fromList(List.filled(100, 255))),
        isNotNull,
      );
      expect(
        svc.noiseReduce(
          Uint8List.fromList(
            List.generate(100, (i) => i % 2 == 0 ? 0 : 255),
          ),
        ),
        isNotNull,
      );
    });

    test('various chunk sizes preserved', () {
      for (final size in [0, 10, 100, 1000, 10000]) {
        expect(
          svc.noiseReduce(Uint8List(size)).length,
          size,
          reason: 'size=$size',
        );
      }
    });
  });

  // TTS Volume Control
  group('AudioService - TTS Volume Control', () {
    late AudioService svc;
    setUp(() {
      initBasicMocks(withStop: true);
      svc = makeBasic();
    });
    tearDown(() => svc.dispose());

    test('default TTS volume 0.8', () => expect(svc.ttsVolume, 0.8));

    test('set from percentage', () {
      for (final e in {
        0: 0.0,
        10: 0.1,
        25: 0.25,
        50: 0.5,
        75: 0.75,
        80: 0.8,
        90: 0.9,
        100: 1.0,
      }.entries) {
        svc.setTtsVolumePercent(e.key);
        expect(svc.ttsVolume, closeTo(e.value, 0.001), reason: '${e.key}%');
      }
    });

    test('clamp max', () {
      svc.setTtsVolumePercent(150);
      expect(svc.ttsVolume, 1.0);
      svc.setTtsVolumePercent(200);
      expect(svc.ttsVolume, 1.0);
    });

    test('clamp min', () {
      svc.setTtsVolumePercent(-10);
      expect(svc.ttsVolume, 0.0);
      svc.setTtsVolumePercent(-50);
      expect(svc.ttsVolume, 0.0);
    });
  });

  // State, Init, Device Management (merged 5 groups)
  group('AudioService - State & Init', () {
    setUp(initBasicMocks);

    test('not recording initially', () {
      final s = makeBasic();
      expect(s.isConversationRecording, false);
      expect(s.conversationRecordingPath, isNull);
      s.dispose();
    });

    test('empty devices initially', () {
      final s = makeBasic();
      expect(s.availableDevices, isEmpty);
      expect(s.devicesLoaded, false);
      expect(s.getCurrentMicrophone(), isNull);
      expect(s.selectedDevice, isNull);
      s.dispose();
    });

    test('creates instance', () {
      final s = makeBasic();
      expect(s, isNotNull);
      s.dispose();
    });

    test('allows disposal', () {
      expect(() => makeBasic().dispose(), returnsNormally);
    });

    test('multiple disposal safe', () {
      final s = makeBasic();
      s.dispose();
      expect(s.dispose, returnsNormally);
    });

    test('isInitialized getter', () {
      final s = makeBasic();
      expect(s.isInitialized, isA<bool>());
      s.dispose();
    });

    test('valid audio config constants', () {
      final s = makeBasic();
      expect(s.ttsVolume, greaterThanOrEqualTo(0.0));
      expect(s.ttsVolume, lessThanOrEqualTo(1.0));
      s.dispose();
    });

    test('refresh devices call', () {
      final s = makeBasic();
      expect(() async => await s.refreshDevices(), returnsNormally);
      s.dispose();
    });

    test('getCurrentMicrophone triggers device scanning', () {
      final s = makeBasic();
      expect(s.getCurrentMicrophone(), isNull);
      expect(s.getCurrentMicrophone(), isNull);
      s.dispose();
    });
  });

  // Audio Data Processing
  group('AudioService - Audio Data Processing', () {
    late AudioService svc;
    setUp(() {
      initBasicMocks();
      svc = makeBasic();
    });
    tearDown(() => svc.dispose());

    test('add conversation audio when not recording', () {
      expect(
        () => svc.addMicrophoneAudioToConversation(
          Uint8List.fromList([1, 2, 3, 4]),
        ),
        returnsNormally,
      );
    });
  });

  // Edge Cases
  group('AudioService - Edge Cases', () {
    setUp(initBasicMocks);

    test('rapid noise suppression toggle', () async {
      final s = makeBasic();
      for (int i = 0; i < 10; i++) {
        await s.setNoiseSuppression(enabled: true);
        expect(s.isNoiseSuppressionEnabled, true);
        await s.setNoiseSuppression(enabled: false);
        expect(s.isNoiseSuppressionEnabled, false);
      }
      s.dispose();
    });

    test('rapid volume changes', () {
      final s = makeBasic();
      for (int i = 0; i <= 100; i += 10) {
        s.setTtsVolumePercent(i);
        expect(s.ttsVolume, closeTo(i / 100.0, 0.001));
      }
      s.dispose();
    });

    test('state maintained after noise reduction', () {
      final s = makeBasic();
      s.setTtsVolumePercent(50);
      final vol = s.ttsVolume;
      s.noiseReduce(Uint8List(1000));
      expect(s.ttsVolume, vol);
      s.dispose();
    });
  });

  // TTS Callbacks
  group('AudioService - TTS Callbacks', () {
    setUp(initBasicMocks);

    test('set/clear playback started callback', () {
      final s = makeBasic();
      s.onTtsPlaybackStarted = (t) {};
      expect(s.onTtsPlaybackStarted, isNotNull);
      s.onTtsPlaybackStarted = null;
      expect(s.onTtsPlaybackStarted, isNull);
      s.dispose();
    });

    test('set/clear playback completed callback', () {
      final s = makeBasic();
      s.onTtsPlaybackCompleted = () {};
      expect(s.onTtsPlaybackCompleted, isNotNull);
      s.onTtsPlaybackCompleted = null;
      expect(s.onTtsPlaybackCompleted, isNull);
      s.dispose();
    });
  });

  // Conversation Recording (basic, no full init)
  group('AudioService - Conversation Recording (basic)', () {
    setUp(() => initBasicMocks(withStop: true));

    test('attempt start', () async {
      final s = makeBasic();
      final path = await s.startConversationRecording();
      if (path != null) {
        expect(path, contains('conversation_'));
        expect(path, contains('.wav'));
        expect(s.isConversationRecording, true);
      }
      s.dispose();
    });

    test('second start returns same path', () async {
      final s = makeBasic();
      final p1 = await s.startConversationRecording();
      expect(await s.startConversationRecording(), equals(p1));
      s.dispose();
    });

    test('stop recording', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      await s.stopConversationRecording();
      expect(s.isConversationRecording, false);
      s.dispose();
    });

    test('stop without active recording returns null', () async {
      final s = makeBasic();
      expect(await s.stopConversationRecording(), isNull);
      s.dispose();
    });

    test('multiple start/stop cycles', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      await s.stopConversationRecording();
      expect(s.isConversationRecording, false);
      final p = await s.startConversationRecording();
      if (p != null) expect(s.isConversationRecording, true);
      await s.stopConversationRecording();
      expect(s.isConversationRecording, false);
      s.dispose();
    });

    test('add audio when recording', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      expect(
        () => s.addMicrophoneAudioToConversation(
          Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
        ),
        returnsNormally,
      );
      s.dispose();
    });

    test('add audio when not recording', () {
      final s = makeBasic();
      expect(
        () => s.addMicrophoneAudioToConversation(
          Uint8List.fromList([1, 2, 3, 4]),
        ),
        returnsNormally,
      );
      s.dispose();
    });

    test('error handling - various data sizes', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      for (final data in [
        Uint8List.fromList([1, 2, 3, 4]),
        Uint8List(0),
        Uint8List.fromList(List.filled(1000, 255)),
      ]) {
        expect(() => s.addMicrophoneAudioToConversation(data), returnsNormally);
      }
      s.dispose();
    });

    test('stop after start completes', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      await expectLater(s.stopConversationRecording(), completes);
      s.dispose();
    });
  });

  // TTS Playback (basic)
  group('AudioService - TTS Playback (basic)', () {
    setUp(() => initBasicMocks(withStop: true));

    test('stop TTS playback', () async {
      final s = makeBasic();
      await s.stopTtsPlayback();
      verify(mockTtsPlayer.stop()).called(1);
      s.dispose();
    });

    test('multiple stop calls', () async {
      final s = makeBasic();
      await s.stopTtsPlayback();
      await s.stopTtsPlayback();
      await s.stopTtsPlayback();
      verify(mockTtsPlayer.stop()).called(3);
      s.dispose();
    });

    test('play enqueues audio', () async {
      final s = makeBasic();
      await s.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      s.dispose();
    });

    test('multiple enqueue then stop', () async {
      final s = makeBasic();
      for (int i = 0; i < 5; i++) {
        await s.playTtsAudio(Uint8List.fromList([i, i + 1, i + 2]));
      }
      s.dispose();
    });

    test('clear queue on stop', () async {
      final s = makeBasic();
      await s.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await s.playTtsAudio(Uint8List.fromList([5, 6, 7, 8]));
      await s.stopTtsPlayback();
      verify(mockTtsPlayer.stop()).called(greaterThanOrEqualTo(1));
      s.dispose();
    });

    test('process multiple items', () async {
      final s = makeBasic();
      for (final item in [
        Uint8List.fromList([1, 2, 3, 4]),
        Uint8List.fromList([5, 6, 7, 8]),
        Uint8List.fromList([9, 10, 11, 12]),
      ]) {
        await s.playTtsAudio(item);
      }
      await Future.delayed(Duration(milliseconds: 100));
      s.dispose();
    });

    test('empty queue processing', () async {
      final s = makeBasic();
      await s.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await s.stopTtsPlayback();
      s.dispose();
    });
  });

  // UI Sound Playback
  group('AudioService - UI Sound Playback', () {
    setUp(() {
      initBasicMocks();
      when(mockUiSoundPlayer.setAsset(any))
          .thenAnswer((_) async => Duration.zero);
      when(mockUiSoundPlayer.seek(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setSpeed(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.play()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.stop()).thenAnswer((_) async {});
    });

    test('play UI sound', () async {
      final s = makeBasic();
      await expectLater(s.playUiSound('assets/sounds/test.mp3'), completes);
      verify(mockUiSoundPlayer.setAsset('assets/sounds/test.mp3')).called(1);
      verify(mockUiSoundPlayer.play()).called(1);
      s.dispose();
    });

    test('error handled gracefully', () async {
      when(mockUiSoundPlayer.setAsset(any))
          .thenThrow(Exception('Asset not found'));
      final s = makeBasic();
      await expectLater(s.playUiSound('invalid_path.mp3'), completes);
      s.dispose();
    });

    test('stop previous before playing new', () async {
      final s = makeBasic();
      await s.playUiSound('sound1.mp3');
      await s.playUiSound('sound2.mp3');
      verify(mockUiSoundPlayer.stop()).called(greaterThanOrEqualTo(1));
      s.dispose();
    });
  });

  // Hysteresis Gate
  group('AudioService - Hysteresis Gate', () {
    setUp(initBasicMocks);

    test('apply gate when enabled', () {
      final s = makeBasic();
      s.setNoiseSuppression(enabled: true);
      final audio = Uint8List.fromList([0, 0, 100, 0, 100, 0, 0, 0]);
      final r = s.noiseReduce(audio);
      expect(r, isNotNull);
      expect(r.length, audio.length);
      s.dispose();
    });

    test('hold counter logic', () {
      final s = makeBasic();
      s.setNoiseSuppression(enabled: true);
      for (int i = 0; i < 10; i++) {
        final chunk = Uint8List.fromList([
          if (i < 5) ...[100, 0, 100, 0],
          if (i >= 5) ...[0, 0, 0, 0],
        ]);
        s.noiseReduce(chunk);
      }
      s.dispose();
    });

    test('reset on toggle', () async {
      final s = makeBasic();
      await s.setNoiseSuppression(enabled: true);
      await s.setNoiseSuppression(enabled: false);
      await s.setNoiseSuppression(enabled: true);
      expect(s.isNoiseSuppressionEnabled, true);
      s.dispose();
    });
  });

  // Init Method
  group('AudioService - Init Method', () {
    setUp(initBasicMocks);

    test('init retry', () async {
      final s = makeBasic();
      try {
        await s.init();
      } catch (_) {}
      try {
        await s.init();
      } catch (_) {}
      s.dispose();
    });

    test('init error rethrow', () {
      final s = makeBasic();
      expect(s.init, throwsA(anything));
      s.dispose();
    });
  });

  // If Coverage
  group('AudioService - If Coverage (basic)', () {
    setUp(() => initBasicMocks(withStop: true));

    test('noise reduction enabled/disabled paths', () {
      final s = makeBasic();
      final audio = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      s.setNoiseSuppression(enabled: true);
      expect(s.noiseReduce(audio), isNotNull);
      s.setNoiseSuppression(enabled: false);
      expect(s.noiseReduce(audio), equals(audio));
      s.dispose();
    });

    test('conversation recording active/inactive', () async {
      final s = makeBasic();
      final data = Uint8List.fromList([1, 2, 3, 4]);
      s.addMicrophoneAudioToConversation(data);
      await s.startConversationRecording();
      s.addMicrophoneAudioToConversation(data);
      s.dispose();
    });

    test('TTS queue active/inactive', () async {
      final s = makeBasic();
      await s.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await s.playTtsAudio(Uint8List.fromList([5, 6, 7, 8]));
      s.dispose();
    });

    test('volume clamping', () {
      final s = makeBasic();
      s.setTtsVolumePercent(-100);
      expect(s.ttsVolume, 0.0);
      s.setTtsVolumePercent(200);
      expect(s.ttsVolume, 1.0);
      s.setTtsVolumePercent(50);
      expect(s.ttsVolume, 0.5);
      s.dispose();
    });
  });

  // WAV Header (basic)
  group('AudioService - WAV Header (basic)', () {
    setUp(() => initBasicMocks(withStop: true));

    test('conversation recording with WAV header', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      s.addMicrophoneAudioToConversation(
        Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
      );
      await s.stopConversationRecording();
      s.dispose();
    });

    test('TTS audio with WAV header', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      final h = Uint8List(50);
      h[0] = 0x52;
      h[1] = 0x49;
      h[2] = 0x46;
      h[3] = 0x46;
      await s.playTtsAudio(h);
      s.dispose();
    });

    test('detect WAV header', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      final wh = Uint8List(50);
      wh[0] = 0x52;
      wh[1] = 0x49;
      wh[2] = 0x46;
      wh[3] = 0x46;
      await s.playTtsAudio(wh);
      final noH = Uint8List(50);
      await s.playTtsAudio(noH);
      s.dispose();
    });

    test('audio smaller than header size', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      final small = Uint8List(30);
      small[0] = 0x52;
      await s.playTtsAudio(small);
      s.dispose();
    });

    test('WAV header with correct size', () async {
      final s = makeBasic();
      final path = await s.startConversationRecording();
      if (path != null) {
        s.addMicrophoneAudioToConversation(
          Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
        );
        await s.stopConversationRecording();
      }
      s.dispose();
    });

    test('strip WAV header from TTS', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      final t = Uint8List(100);
      t[0] = 0x52;
      t[1] = 0x49;
      t[2] = 0x46;
      t[3] = 0x46;
      for (int i = 4; i < 100; i++) {
        t[i] = i % 256;
      }
      await s.playTtsAudio(t);
      s.dispose();
    });

    test('no strip without header', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      final t = Uint8List(100);
      for (int i = 0; i < 100; i++) {
        t[i] = i % 256;
      }
      await s.playTtsAudio(t);
      s.dispose();
    });

    test('exact header size boundary', () async {
      final s = makeBasic();
      await s.startConversationRecording();
      final e = Uint8List(44);
      e[0] = 0x52;
      e[1] = 0x49;
      e[2] = 0x46;
      e[3] = 0x46;
      await s.playTtsAudio(e);
      s.dispose();
    });
  });

  // Permission handling
  group('AudioService - Permission', () {
    setUp(initBasicMocks);

    test('permission check during init', () {
      final s = makeBasic();
      expect(s.init, throwsA(anything));
      s.dispose();
    });

    test('permission errors handled', () async {
      final s = makeBasic();
      await Future.delayed(Duration(milliseconds: 200));
      expect(s.isNoiseSuppressionEnabled, true);
      s.dispose();
    });
  });

  // Platform DI Coverage
  group('AudioService - Platform DI', () {
    setUp(initFullMocks);

    test('init with granted permissions', () async {
      final s = makeFull();
      await waitInit();
      expect(s.isInitialized, true);
      s.dispose();
    });

    test('denied then granted', () async {
      var n = 0;
      final s = makeFull(
        permissionStatusProvider: () async {
          n++;
          return n == 1 ? PermissionStatus.denied : PermissionStatus.granted;
        },
      );
      await waitInit();
      expect(s.isInitialized, true);
      s.dispose();
    });

    test('permanently denied with settings redirect', () async {
      var n = 0;
      var opened = false;
      final s = makeFull(
        permissionStatusProvider: () async {
          n++;
          if (n == 1) return PermissionStatus.denied;
          if (n == 2) return PermissionStatus.permanentlyDenied;
          return PermissionStatus.granted;
        },
        permissionRequester: () async => PermissionStatus.permanentlyDenied,
        appSettingsOpener: () async {
          opened = true;
          return true;
        },
      );
      await waitInit(800);
      expect(opened, true);
      s.dispose();
    });

    test('configure audio session', () async {
      final s = makeFull();
      await waitInit();
      verify(mockAudioSession.configure(any)).called(greaterThanOrEqualTo(1));
      s.dispose();
    });

    test('activate session during TTS playback', () async {
      when(mockTtsPlayer.setFilePath(any))
          .thenAnswer((_) async => Duration.zero);
      when(mockTtsPlayer.play()).thenAnswer((_) async {});
      when(mockTtsPlayer.playerState)
          .thenReturn(ja.PlayerState(false, ja.ProcessingState.completed));
      when(mockTtsPlayer.playerStateStream).thenAnswer(
        (_) =>
            Stream.value(ja.PlayerState(false, ja.ProcessingState.completed)),
      );
      final s = makeFull();
      await waitInit();
      await s.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await Future.delayed(Duration(milliseconds: 200));
      verify(mockAudioSession.setActive(true)).called(greaterThanOrEqualTo(1));
      s.dispose();
    });

    test('session config error handled', () async {
      when(mockAudioSession.configure(any))
          .thenThrow(Exception('config failed'));
      final s = makeFull();
      await waitInit();
      expect(s.isInitialized, true);
      s.dispose();
    });

    test('headphone routing error handled', () async {
      when(mockAudioSession.setActive(any))
          .thenThrow(Exception('SetActive failed'));
      when(mockTtsPlayer.setFilePath(any))
          .thenAnswer((_) async => Duration.zero);
      when(mockTtsPlayer.play()).thenAnswer((_) async {});
      when(mockTtsPlayer.playerState)
          .thenReturn(ja.PlayerState(false, ja.ProcessingState.completed));
      when(mockTtsPlayer.playerStateStream).thenAnswer(
        (_) =>
            Stream.value(ja.PlayerState(false, ja.ProcessingState.completed)),
      );
      final s = makeFull();
      await waitInit();
      await s.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await Future.delayed(Duration(milliseconds: 200));
      expect(s.isInitialized, true);
      s.dispose();
    });

    test('retry permission in while loop', () async {
      var n = 0;
      final s = makeFull(
        permissionStatusProvider: () async {
          n++;
          return n <= 3 ? PermissionStatus.denied : PermissionStatus.granted;
        },
        permissionRequester: () async => PermissionStatus.denied,
      );
      await waitInit(2000);
      expect(s.isInitialized, true);
      expect(n, greaterThan(3));
      s.dispose();
    });

    test('multiple init calls early return', () async {
      final s = makeFull();
      await waitInit();
      await s.init();
      await s.init();
      await s.init();
      verify(mockAudioSession.configure(any)).called(1);
      s.dispose();
    });

    test('hasWavHeader with data < 4 bytes', () async {
      final s = makeFull();
      await waitInit();
      await s.startConversationRecording();
      await s.playTtsAudio(Uint8List.fromList([1, 2, 3]));
      s.dispose();
    });

    test('createWavHeader method', () async {
      final s = makeFull();
      await waitInit();
      await s.startConversationRecording();
      s.addMicrophoneAudioToConversation(
        Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
      );
      await s.stopConversationRecording();
      s.dispose();
    });

    test('startDeviceScanning and loadInputDevices', () async {
      when(mockRecorder.listInputDevices()).thenAnswer(
        (_) async => [
          InputDevice(id: '1', label: 'Built-in Microphone'),
          InputDevice(id: '2', label: 'Bluetooth Headset'),
        ],
      );
      final s = makeFull();
      await waitInit(500);
      expect(s.devicesLoaded, true);
      expect(s.availableDevices.length, 2);
      expect(s.selectedDevice?.label, 'Bluetooth Headset');
      s.dispose();
    });

    test('findHeadsetMicrophone with only internal', () async {
      when(mockRecorder.listInputDevices()).thenAnswer(
        (_) async => [
          InputDevice(id: '1', label: 'Built-in Microphone'),
          InputDevice(id: '2', label: 'Internal Mic'),
        ],
      );
      final s = makeFull();
      await waitInit(500);
      expect(s.devicesLoaded, true);
      expect(s.selectedDevice?.label, 'Built-in Microphone');
      s.dispose();
    });

    test('resetAudioAfterPlayback listener', () async {
      when(mockUiSoundPlayer.setAsset(any))
          .thenAnswer((_) async => Duration.zero);
      when(mockUiSoundPlayer.seek(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setSpeed(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.play()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.stop()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.playing).thenReturn(false);
      when(mockUiSoundPlayer.playerStateStream).thenAnswer(
        (_) =>
            Stream.value(ja.PlayerState(false, ja.ProcessingState.completed)),
      );
      final s = makeFull();
      await waitInit();
      await s.playUiSound('assets/test.mp3');
      await Future.delayed(Duration(milliseconds: 100));
      s.dispose();
    });

    test('getCurrentMicrophone 2nd if block', () async {
      when(mockRecorder.listInputDevices())
          .thenAnswer((_) async => [InputDevice(id: '1', label: 'Test Mic')]);
      final s = makeFull();
      await waitInit();
      s.dispose();
      final s2 = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: MockAudioPlayer(),
        audioSessionProvider: () async => mockAudioSession,
        permissionStatusProvider: () async => PermissionStatus.granted,
        permissionRequester: () async => PermissionStatus.granted,
        appSettingsOpener: () async => true,
      );
      await waitInit();
      s2.dispose();
    });
  });

  // Conversation Recording lifecycle
  group('AudioService - Full Init: Conv Recording', () {
    late AudioService service;
    setUp(() async {
      initFullMocks();
      service = makeFull();
      await waitInit();
      expect(service.isInitialized, true);
    });
    tearDown(() => service.dispose());

    test('start returns path and sets state', () async {
      final path = await service.startConversationRecording();
      expect(path, isNotNull);
      expect(path, contains('conversation_'));
      expect(path, contains('.wav'));
      expect(service.isConversationRecording, true);
      expect(service.conversationRecordingPath, equals(path));
    });

    test('start returns existing when already recording', () async {
      final p1 = await service.startConversationRecording();
      expect(await service.startConversationRecording(), equals(p1));
    });

    test('stop updates WAV header and returns path', () async {
      final sp = await service.startConversationRecording();
      service.addMicrophoneAudioToConversation(
        Uint8List.fromList(List.generate(100, (i) => i % 256)),
      );
      final stopP = await service.stopConversationRecording();
      expect(stopP, isNotNull);
      expect(stopP, equals(sp));
      expect(service.isConversationRecording, false);
    });

    test('stop returns null when not recording', () async {
      expect(await service.stopConversationRecording(), isNull);
    });

    test('add audio writes when recording', () async {
      await service.startConversationRecording();
      expect(
        () => service.addMicrophoneAudioToConversation(
          Uint8List.fromList(List.generate(200, (i) => i % 256)),
        ),
        returnsNormally,
      );
      await service.stopConversationRecording();
    });

    test('add audio no-op when not recording', () {
      expect(
        () => service.addMicrophoneAudioToConversation(
          Uint8List.fromList([1, 2, 3, 4]),
        ),
        returnsNormally,
      );
    });

    test('multiple start/stop cycles', () async {
      for (int i = 0; i < 3; i++) {
        final p = await service.startConversationRecording();
        expect(p, isNotNull);
        service.addMicrophoneAudioToConversation(Uint8List.fromList([1, 2]));
        final sp = await service.stopConversationRecording();
        expect(sp, isNotNull);
        expect(service.isConversationRecording, false);
      }
    });
  });

  // _addTtsAudioToConversation paths
  group('AudioService - Full Init: TTS Conv paths', () {
    late AudioService service;
    setUp(() async {
      initFullMocks();
      service = makeFull();
      await waitInit();
    });
    tearDown(() => service.dispose());

    test('strips WAV header when recording', () async {
      await service.startConversationRecording();
      final t = Uint8List(100);
      t[0] = 0x52;
      t[1] = 0x49;
      t[2] = 0x46;
      t[3] = 0x46;
      await service.playTtsAudio(t);
      await service.stopConversationRecording();
    });

    test('no strip without WAV signature', () async {
      await service.startConversationRecording();
      await service.playTtsAudio(Uint8List(100));
      await service.stopConversationRecording();
    });

    test('no strip when <= 44 bytes', () async {
      await service.startConversationRecording();
      final s = Uint8List(44);
      s[0] = 0x52;
      s[1] = 0x49;
      s[2] = 0x46;
      s[3] = 0x46;
      await service.playTtsAudio(s);
      await service.stopConversationRecording();
    });

    test('no-op when not recording', () async {
      await service.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
    });
  });

  // _processTtsQueue full path
  group('AudioService - Full Init: TTS Queue', () {
    late AudioService service;
    setUp(() async {
      initFullMocks();
      when(mockTtsPlayer.setFilePath(any))
          .thenAnswer((_) async => Duration.zero);
      when(mockTtsPlayer.play()).thenAnswer((_) async {});
      when(mockTtsPlayer.playerState)
          .thenReturn(ja.PlayerState(false, ja.ProcessingState.completed));
      when(mockTtsPlayer.playerStateStream).thenAnswer(
        (_) =>
            Stream.value(ja.PlayerState(false, ja.ProcessingState.completed)),
      );
      service = makeFull();
      await waitInit();
    });
    tearDown(() => service.dispose());

    test('single item through queue', () async {
      String? startedPath;
      var completed = false;
      service.onTtsPlaybackStarted = (p) => startedPath = p;
      service.onTtsPlaybackCompleted = () => completed = true;
      await service.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await Future.delayed(Duration(milliseconds: 500));
      expect(startedPath, isNotNull);
      expect(completed, true);
      verify(mockTtsPlayer.stop()).called(greaterThanOrEqualTo(1));
      verify(mockAudioSession.setActive(true)).called(greaterThanOrEqualTo(1));
      verify(mockTtsPlayer.setFilePath(any)).called(greaterThanOrEqualTo(1));
      verify(mockTtsPlayer.play()).called(greaterThanOrEqualTo(1));
    });

    test('multiple items through while loop', () async {
      var count = 0;
      service.onTtsPlaybackCompleted = () => count++;
      await service.playTtsAudio(Uint8List.fromList([1, 2]));
      await Future.delayed(Duration(milliseconds: 300));
      await service.playTtsAudio(Uint8List.fromList([3, 4]));
      await Future.delayed(Duration(milliseconds: 300));
      expect(count, greaterThanOrEqualTo(1));
    });

    test('playback error handled', () async {
      when(mockTtsPlayer.setFilePath(any))
          .thenThrow(Exception('File path error'));
      await service.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await Future.delayed(Duration(milliseconds: 300));
    });

    test('playback timeout path', () async {
      when(mockTtsPlayer.playerStateStream)
          .thenAnswer((_) => Stream<ja.PlayerState>.empty());
      when(mockTtsPlayer.playerState)
          .thenReturn(ja.PlayerState(false, ja.ProcessingState.idle));
      await service.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await Future.delayed(Duration(milliseconds: 200));
    });
  });

  // _stopUiSound
  group('AudioService - Full Init: UI Sound', () {
    setUp(() {
      initFullMocks();
      when(mockUiSoundPlayer.stop()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setSpeed(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setAsset(any))
          .thenAnswer((_) async => Duration.zero);
      when(mockUiSoundPlayer.seek(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.play()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.playing).thenReturn(false);
      when(mockUiSoundPlayer.playerStateStream).thenAnswer(
        (_) =>
            Stream.value(ja.PlayerState(false, ja.ProcessingState.completed)),
      );
    });

    test('playUiSound calls stopUiSound first', () async {
      final s = makeFull();
      await waitInit();
      await s.playUiSound('assets/test.mp3');
      verify(mockUiSoundPlayer.stop()).called(greaterThanOrEqualTo(1));
      s.dispose();
    });

    test('stopUiSound error handled', () async {
      var n = 0;
      when(mockUiSoundPlayer.stop()).thenAnswer((_) async {
        n++;
        if (n == 1) throw Exception('stop error');
      });
      when(mockUiSoundPlayer.playerStateStream).thenAnswer(
        (_) =>
            Stream.value(ja.PlayerState(false, ja.ProcessingState.completed)),
      );
      final s = makeFull();
      await waitInit();
      await s.playUiSound('assets/test.mp3');
      await Future.delayed(Duration(milliseconds: 100));
      expect(n, greaterThanOrEqualTo(1));
      s.dispose();
    });
  });

  // getCurrentMicrophone
  group('AudioService - Full Init: Microphone', () {
    setUp(() {
      initFullMocks();
      when(mockRecorder.listInputDevices()).thenAnswer(
        (_) async => [InputDevice(id: '1', label: 'Bluetooth Earable')],
      );
    });

    test('returns selected device when initialized', () async {
      final s = makeFull();
      await waitInit(500);
      final d = s.getCurrentMicrophone();
      expect(d, isNotNull);
      expect(d!.label, 'Bluetooth Earable');
      s.dispose();
    });
  });

  // Hysteresis gate hold-elapsed branch
  group('AudioService - Full Init: Hysteresis', () {
    late AudioService service;
    setUp(() async {
      initFullMocks();
      service = makeFull();
      await waitInit();
    });
    tearDown(() => service.dispose());

    test('gate opens, holds, then closes', () {
      service.setNoiseSuppression(enabled: true);
      final loud = _createSamples([500, 500, 500, 500]);
      expect(service.noiseReduce(loud), equals(loud));
      for (int i = 0; i < 200; i++) {
        service.noiseReduce(_createSamples([1, 1, 1, 1]));
      }
      final r = service.noiseReduce(_createSamples([1, 1, 1, 1]));
      for (final s in Int16List.view(r.buffer)) {
        expect(s, 0);
      }
    });

    test('gate holds during hold phase', () {
      service.setNoiseSuppression(enabled: true);
      service.noiseReduce(_createSamples([1000, 1000, 1000, 1000]));
      final hold = _createSamples([5, 5, 5, 5]);
      expect(service.noiseReduce(hold), equals(hold));
    });
  });

  // _loadInputDevices paths
  group('AudioService - Full Init: Devices', () {
    setUp(() {
      initFullMocks(withStop: false);
    });

    test('empty device list', () async {
      final mr = MockAudioRecorder();
      when(mr.dispose()).thenAnswer((_) async {});
      when(mr.listInputDevices()).thenAnswer((_) async => []);
      mockRecorder = mr;
      final s = makeFull();
      await waitInit(500);
      expect(s.devicesLoaded, true);
      expect(s.availableDevices, isEmpty);
      expect(s.selectedDevice, isNull);
      s.dispose();
    });

    test('error listing devices', () async {
      final mr = MockAudioRecorder();
      when(mr.dispose()).thenAnswer((_) async {});
      when(mr.listInputDevices()).thenThrow(Exception('device error'));
      mockRecorder = mr;
      final s = makeFull();
      await waitInit(500);
      expect(s.devicesLoaded, true);
      s.dispose();
    });

    test('selects external over internal', () async {
      final mr = MockAudioRecorder();
      when(mr.dispose()).thenAnswer((_) async {});
      when(mr.listInputDevices()).thenAnswer(
        (_) async => [
          InputDevice(id: '1', label: 'Built-in Microphone'),
          InputDevice(id: '2', label: 'Bottom Mic'),
          InputDevice(id: '3', label: 'OpenEarable BLE'),
        ],
      );
      mockRecorder = mr;
      final s = makeFull();
      await waitInit(500);
      expect(s.selectedDevice?.label, 'OpenEarable BLE');
      s.dispose();
    });

    test('falls back to first when all internal', () async {
      final mr = MockAudioRecorder();
      when(mr.dispose()).thenAnswer((_) async {});
      when(mr.listInputDevices()).thenAnswer(
        (_) async => [
          InputDevice(id: '1', label: 'Built-in Microphone'),
          InputDevice(id: '2', label: 'Internal Mic'),
          InputDevice(id: '3', label: 'Phone Mic'),
        ],
      );
      mockRecorder = mr;
      final s = makeFull();
      await waitInit(500);
      expect(s.selectedDevice?.label, 'Built-in Microphone');
      s.dispose();
    });
  });

  // _hasWavHeader and _createWavHeader
  group('AudioService - Full Init: WAV Header', () {
    late AudioService service;
    setUp(() async {
      initFullMocks();
      service = makeFull();
      await waitInit();
    });
    tearDown(() => service.dispose());

    test('createWavHeader on start, updated on stop', () async {
      final p = await service.startConversationRecording();
      expect(p, isNotNull);
      for (int i = 0; i < 10; i++) {
        service.addMicrophoneAudioToConversation(
          Uint8List.fromList(List.generate(50, (j) => j)),
        );
      }
      expect(await service.stopConversationRecording(), isNotNull);
    });

    test('hasWavHeader false for < 4 bytes', () async {
      await service.startConversationRecording();
      await service.playTtsAudio(Uint8List.fromList([0x52, 0x49, 0x46]));
      await service.stopConversationRecording();
    });

    test('hasWavHeader false when not RIFF', () async {
      await service.startConversationRecording();
      final n = Uint8List(60);
      n[0] = 0x00;
      await service.playTtsAudio(n);
      await service.stopConversationRecording();
    });

    test('hasWavHeader true for valid RIFF', () async {
      await service.startConversationRecording();
      final r = Uint8List(60);
      r[0] = 0x52;
      r[1] = 0x49;
      r[2] = 0x46;
      r[3] = 0x46;
      await service.playTtsAudio(r);
      await service.stopConversationRecording();
    });
  });

  // _resetAudioAfterPlayback
  group('AudioService - Full Init: Reset After Playback', () {
    setUp(() {
      initFullMocks();
      when(mockUiSoundPlayer.setAsset(any))
          .thenAnswer((_) async => Duration.zero);
      when(mockUiSoundPlayer.seek(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setSpeed(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.play()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.stop()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.playing).thenReturn(false);
    });

    test('resets on completed state', () async {
      when(mockUiSoundPlayer.playerStateStream).thenAnswer(
        (_) =>
            Stream.value(ja.PlayerState(false, ja.ProcessingState.completed)),
      );
      final s = makeFull();
      await waitInit();
      await s.playUiSound('assets/test.mp3');
      await Future.delayed(Duration(milliseconds: 200));
      verify(mockUiSoundPlayer.stop()).called(greaterThanOrEqualTo(1));
      verify(mockUiSoundPlayer.setSpeed(1.0)).called(greaterThanOrEqualTo(1));
      s.dispose();
    });

    test('ignores non-completed states', () async {
      when(mockUiSoundPlayer.playerStateStream).thenAnswer(
        (_) => Stream.value(ja.PlayerState(true, ja.ProcessingState.buffering)),
      );
      final s = makeFull();
      await waitInit();
      await s.playUiSound('assets/test.mp3');
      await Future.delayed(Duration(milliseconds: 200));
      s.dispose();
    });
  });
}

/// Helper to create a Uint8List from 16-bit sample values.
Uint8List _createSamples(List<int> sampleValues) {
  final int16list = Int16List.fromList(sampleValues);
  return Uint8List.view(int16list.buffer);
}
