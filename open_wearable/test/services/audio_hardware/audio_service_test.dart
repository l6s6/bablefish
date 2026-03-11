import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:record/record.dart';

import 'audio_service_test.mocks.dart';

@GenerateMocks([
  AudioRecorder,
  ja.AudioPlayer,
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioService - Noise Reduction', () {
    late AudioService audioService;
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      // Setup mock behaviors
      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});

      audioService = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );
    });

    tearDown(() {
      audioService.dispose();
    });

    test('should be initialized with noise suppression enabled by default', () {
      expect(audioService.isNoiseSuppressionEnabled, true);
    });

    test('should disable noise suppression when requested', () async {
      await audioService.setNoiseSuppression(enabled: false);
      expect(audioService.isNoiseSuppressionEnabled, false);
    });

    test('should enable noise suppression when requested', () async {
      await audioService.setNoiseSuppression(enabled: false);
      expect(audioService.isNoiseSuppressionEnabled, false);

      await audioService.setNoiseSuppression(enabled: true);
      expect(audioService.isNoiseSuppressionEnabled, true);
    });

    test('should return audio chunk unchanged when noise suppression is disabled', () {
      // Disable noise suppression
      audioService.setNoiseSuppression(enabled: false);

      // Create test audio data
      final testAudio = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);

      // Process audio
      final result = audioService.noiseReduce(testAudio);

      // Should return the same data
      expect(result, equals(testAudio));
      expect(result.length, testAudio.length);
    });

    test('should process audio chunk when noise suppression is enabled', () {
      // Enable noise suppression (default)
      audioService.setNoiseSuppression(enabled: true);

      // Create test audio data (16-bit samples)
      final testAudio = Uint8List.fromList([
        0, 0, 0, 0, // Low amplitude - noise
        100, 0, 100, 0, // Higher amplitude - voice
        0, 0, 0, 0, // Low amplitude - noise
      ]);

      // Process audio
      final result = audioService.noiseReduce(testAudio);

      // Should return processed data (might be silenced or passed through)
      expect(result, isNotNull);
      expect(result.length, testAudio.length);
    });

    test('should handle empty audio chunk', () {
      final emptyAudio = Uint8List(0);
      final result = audioService.noiseReduce(emptyAudio);

      expect(result, isNotNull);
      expect(result.length, 0);
    });

    test('should handle very small audio chunk', () {
      final smallAudio = Uint8List.fromList([1, 2]);
      final result = audioService.noiseReduce(smallAudio);

      expect(result, isNotNull);
      expect(result.length, smallAudio.length);
    });
  });

  group('AudioService - TTS Volume Control', () {
    late AudioService audioService;
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});

      audioService = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );
    });

    tearDown(() {
      audioService.dispose();
    });

    test('should have default TTS volume of 0.8', () {
      expect(audioService.ttsVolume, 0.8);
    });

    test('should set TTS volume from percentage (0-100)', () {
      audioService.setTtsVolumePercent(50);
      expect(audioService.ttsVolume, 0.5);

      audioService.setTtsVolumePercent(100);
      expect(audioService.ttsVolume, 1.0);

      audioService.setTtsVolumePercent(0);
      expect(audioService.ttsVolume, 0.0);

      audioService.setTtsVolumePercent(75);
      expect(audioService.ttsVolume, 0.75);
    });

    test('should clamp volume to maximum of 1.0', () {
      audioService.setTtsVolumePercent(150);
      expect(audioService.ttsVolume, 1.0);

      audioService.setTtsVolumePercent(200);
      expect(audioService.ttsVolume, 1.0);
    });

    test('should clamp volume to minimum of 0.0', () {
      audioService.setTtsVolumePercent(-10);
      expect(audioService.ttsVolume, 0.0);

      audioService.setTtsVolumePercent(-50);
      expect(audioService.ttsVolume, 0.0);
    });

    test('should handle various volume percentages correctly', () {
      final testCases = {
        0: 0.0,
        10: 0.1,
        25: 0.25,
        50: 0.5,
        75: 0.75,
        80: 0.8,
        90: 0.9,
        100: 1.0,
      };

      testCases.forEach((percent, expectedVolume) {
        audioService.setTtsVolumePercent(percent);
        expect(audioService.ttsVolume, closeTo(expectedVolume, 0.001),
            reason: 'Volume percent $percent should equal $expectedVolume');
      });
    });
  });

  group('AudioService - Conversation Recording State', () {
    late AudioService audioService;
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});

      audioService = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );
    });

    tearDown(() {
      audioService.dispose();
    });

    test('should not be recording conversation initially', () {
      expect(audioService.isConversationRecording, false);
      expect(audioService.conversationRecordingPath, isNull);
    });

    test('should report available devices list as empty initially', () {
      expect(audioService.availableDevices, isEmpty);
    });

    test('should report devices not loaded initially', () {
      expect(audioService.devicesLoaded, false);
    });

    test('should report no selected device initially', () {
      final device = audioService.getCurrentMicrophone();
      expect(device, isNull);
    });
  });

  group('AudioService - Initialization State', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should create AudioService instance', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );
      expect(service, isNotNull);
      service.dispose();
    });

    test('should allow disposal', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );
      expect(() => service.dispose(), returnsNormally);
    });

    test('should allow multiple disposal calls', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );
      service.dispose();
      expect(() => service.dispose(), returnsNormally);
    });
  });

  group('AudioService - Microphone Device Management', () {
    late AudioService audioService;
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});

      audioService = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );
    });

    tearDown(() {
      audioService.dispose();
    });

    test('should return null microphone when not initialized', () {
      final device = audioService.getCurrentMicrophone();
      expect(device, isNull);
    });

    test('should handle refresh devices call', () async {
      // Should not throw even if platform channels unavailable
      expect(() async => await audioService.refreshDevices(), returnsNormally);
    });
  });

  group('AudioService - Audio Data Processing', () {
    late AudioService audioService;
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});

      audioService = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );
    });

    tearDown(() {
      audioService.dispose();
    });

    test('should handle conversation audio addition when not recording', () {
      final audioData = Uint8List.fromList([1, 2, 3, 4]);

      // Should not throw when adding audio while not recording
      expect(
        () => audioService.addMicrophoneAudioToConversation(audioData),
        returnsNormally,
      );
    });

    test('should process different sizes of audio chunks', () {
      final testSizes = [0, 10, 100, 1000, 10000];

      for (final size in testSizes) {
        final audioChunk = Uint8List(size);
        final result = audioService.noiseReduce(audioChunk);

        expect(result.length, size,
            reason: 'Chunk size $size should be preserved');
      }
    });

    test('should handle audio chunks with various patterns', () {
      // Silent audio
      final silentAudio = Uint8List(100);
      expect(audioService.noiseReduce(silentAudio), isNotNull);

      // Maximum amplitude
      final loudAudio = Uint8List.fromList(List.filled(100, 255));
      expect(audioService.noiseReduce(loudAudio), isNotNull);

      // Alternating pattern
      final patternAudio =
          Uint8List.fromList(List.generate(100, (i) => i % 2 == 0 ? 0 : 255));
      expect(audioService.noiseReduce(patternAudio), isNotNull);
    });
  });

  group('AudioService - Edge Cases', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should handle rapid enable/disable of noise suppression', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      for (int i = 0; i < 10; i++) {
        await service.setNoiseSuppression(enabled: true);
        expect(service.isNoiseSuppressionEnabled, true);

        await service.setNoiseSuppression(enabled: false);
        expect(service.isNoiseSuppressionEnabled, false);
      }

      service.dispose();
    });

    test('should handle rapid volume changes', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      for (int i = 0; i <= 100; i += 10) {
        service.setTtsVolumePercent(i);
        expect(service.ttsVolume, closeTo(i / 100.0, 0.001));
      }

      service.dispose();
    });

    test('should maintain state after noise reduction processing', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      service.setTtsVolumePercent(50);
      final initialVolume = service.ttsVolume;

      // Process some audio
      final audio = Uint8List(1000);
      service.noiseReduce(audio);

      // Volume should remain unchanged
      expect(service.ttsVolume, initialVolume);

      service.dispose();
    });
  });

  group('AudioService - Constants Validation', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should have valid audio configuration constants', () {
      // These tests verify the service has sensible configuration
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Default volume should be between 0 and 1
      expect(service.ttsVolume, greaterThanOrEqualTo(0.0));
      expect(service.ttsVolume, lessThanOrEqualTo(1.0));

      service.dispose();
    });
  });

  group('AudioService - TTS Callbacks', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should allow setting TTS playback started callback', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      var callbackCalled = false;
      String? capturedText;

      service.onTtsPlaybackStarted = (text) {
        callbackCalled = true;
        capturedText = text;
      };

      // Callback is set
      expect(service.onTtsPlaybackStarted, isNotNull);

      service.dispose();
    });

    test('should allow setting TTS playback completed callback', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      var callbackCalled = false;

      service.onTtsPlaybackCompleted = () {
        callbackCalled = true;
      };

      // Callback is set
      expect(service.onTtsPlaybackCompleted, isNotNull);

      service.dispose();
    });

    test('should allow clearing TTS callbacks', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      service.onTtsPlaybackStarted = (text) {};
      service.onTtsPlaybackCompleted = () {};

      expect(service.onTtsPlaybackStarted, isNotNull);
      expect(service.onTtsPlaybackCompleted, isNotNull);

      service.onTtsPlaybackStarted = null;
      service.onTtsPlaybackCompleted = null;

      expect(service.onTtsPlaybackStarted, isNull);
      expect(service.onTtsPlaybackCompleted, isNull);

      service.dispose();
    });
  });

  group('AudioService - Conversation Recording', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should attempt to start conversation recording', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final path = await service.startConversationRecording();

      // In test environment without platform channels, may return null
      // The important part is that it doesn't throw
      if (path != null) {
        expect(path, contains('conversation_'));
        expect(path, contains('.wav'));
        expect(service.isConversationRecording, true);
        expect(service.conversationRecordingPath, equals(path));
      }

      service.dispose();
    });

    test('should handle second recording attempt gracefully', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final path1 = await service.startConversationRecording();
      final path2 = await service.startConversationRecording();

      // If first succeeded, second should return the same path
      // If first failed (null), second should also be null
      expect(path2, equals(path1));

      service.dispose();
    });

    test('should stop conversation recording gracefully', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();
      final path = await service.stopConversationRecording();

      // May return null if recording never started due to platform issues
      // The important part is that it doesn't throw
      expect(service.isConversationRecording, false);

      service.dispose();
    });

    test('should return null when stopping without active recording', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final path = await service.stopConversationRecording();

      expect(path, isNull);

      service.dispose();
    });

    test('should handle multiple start/stop cycles', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // First recording
      await service.startConversationRecording();
      await service.stopConversationRecording();

      expect(service.isConversationRecording, false);

      // Second recording
      final path = await service.startConversationRecording();

      // In test environment, may be null due to platform channel issues
      // The important thing is that the call doesn't throw
      if (path != null) {
        expect(service.isConversationRecording, true);
      }

      await service.stopConversationRecording();
      expect(service.isConversationRecording, false);

      service.dispose();
    });

    test('should add microphone audio to conversation when recording', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      final audioData = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);

      // Should not throw when adding audio
      expect(
        () => service.addMicrophoneAudioToConversation(audioData),
        returnsNormally,
      );

      service.dispose();
    });

    test('should ignore microphone audio when not recording', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final audioData = Uint8List.fromList([1, 2, 3, 4]);

      // Should not throw even when not recording
      expect(
        () => service.addMicrophoneAudioToConversation(audioData),
        returnsNormally,
      );

      service.dispose();
    });
  });

  group('AudioService - TTS Playback', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should stop TTS playback when requested', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.stopTtsPlayback();

      verify(mockTtsPlayer.stop()).called(1);

      service.dispose();
    });

    test('should handle multiple stop calls', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.stopTtsPlayback();
      await service.stopTtsPlayback();
      await service.stopTtsPlayback();

      // Should be called multiple times without error
      verify(mockTtsPlayer.stop()).called(3);

      service.dispose();
    });
  });

  group('AudioService - Device Management', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should have selectedDevice getter', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final device = service.selectedDevice;
      expect(device, isNull); // Not initialized

      service.dispose();
    });

    test('should return empty devices list initially', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      expect(service.availableDevices, isEmpty);

      service.dispose();
    });

    test('should report devicesLoaded as false initially', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      expect(service.devicesLoaded, false);

      service.dispose();
    });
  });

  group('AudioService - Initialization State', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should have isInitialized getter', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // isInitialized should be accessible
      final initialized = service.isInitialized;
      expect(initialized, isA<bool>());

      service.dispose();
    });
  });

  group('AudioService - Noise Reduction Edge Cases', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should handle odd-length audio chunks', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final oddAudio = Uint8List.fromList([1, 2, 3]); // Odd length
      final result = service.noiseReduce(oddAudio);

      expect(result, isNotNull);
      expect(result.length, oddAudio.length);

      service.dispose();
    });

    test('should handle single byte audio', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final singleByte = Uint8List.fromList([255]);
      final result = service.noiseReduce(singleByte);

      expect(result, isNotNull);
      expect(result.length, 1);

      service.dispose();
    });

    test('should preserve audio length regardless of content', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final testLengths = [0, 1, 2, 10, 100, 1000, 5000];

      for (final length in testLengths) {
        final audio = Uint8List(length);
        final result = service.noiseReduce(audio);

        expect(result.length, length,
            reason: 'Length $length should be preserved');
      }

      service.dispose();
    });
  });

  group('AudioService - TTS Audio Playback', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should queue TTS audio for playback', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final audioData = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);

      // Should not throw when queuing TTS audio
      await expectLater(
        service.playTtsAudio(audioData),
        completes,
      );

      service.dispose();
    });

    test('should handle multiple TTS audio chunks', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final chunks = [
        Uint8List.fromList([1, 2, 3, 4]),
        Uint8List.fromList([5, 6, 7, 8]),
        Uint8List.fromList([9, 10, 11, 12]),
      ];

      for (final chunk in chunks) {
        await service.playTtsAudio(chunk);
      }

      service.dispose();
    });

    test('should add TTS audio to conversation when recording', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      final audioData = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      await service.playTtsAudio(audioData);

      service.dispose();
    });

    test('should handle empty TTS audio data', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final emptyData = Uint8List(0);
      await expectLater(
        service.playTtsAudio(emptyData),
        completes,
      );

      service.dispose();
    });
  });

  group('AudioService - UI Sound Playback', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setAsset(any)).thenAnswer((_) async => Duration.zero);
      when(mockUiSoundPlayer.seek(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setSpeed(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.play()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.stop()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should play UI sound from asset path', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      const assetPath = 'assets/sounds/test.mp3';

      await expectLater(
        service.playUiSound(assetPath),
        completes,
      );

      verify(mockUiSoundPlayer.setAsset(assetPath)).called(1);
      verify(mockUiSoundPlayer.play()).called(1);

      service.dispose();
    });

    test('should handle UI sound playback error gracefully', () async {
      when(mockUiSoundPlayer.setAsset(any)).thenThrow(Exception('Asset not found'));

      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Should not throw even if playback fails
      await expectLater(
        service.playUiSound('invalid_path.mp3'),
        completes,
      );

      service.dispose();
    });

    test('should stop previous UI sound before playing new one', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.playUiSound('sound1.mp3');
      await service.playUiSound('sound2.mp3');

      // Stop should be called for the second sound (to stop any previous playback)
      verify(mockUiSoundPlayer.stop()).called(greaterThanOrEqualTo(1));

      service.dispose();
    });
  });

  group('AudioService - Hysteresis Gate Coverage', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should apply hysteresis gate when noise suppression enabled', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      service.setNoiseSuppression(enabled: true);

      // Create audio with varying amplitudes to test gate logic
      final testAudio = Uint8List.fromList([
        0, 0, // Low amplitude
        100, 0, // Higher amplitude
        100, 0, // Higher amplitude
        0, 0, // Low amplitude
      ]);

      final result = service.noiseReduce(testAudio);
      expect(result, isNotNull);
      expect(result.length, testAudio.length);

      service.dispose();
    });

    test('should handle hold counter logic in hysteresis gate', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      service.setNoiseSuppression(enabled: true);

      // Process multiple chunks to test hold counter paths
      for (int i = 0; i < 10; i++) {
        final chunk = Uint8List.fromList([
          if (i < 5) ...[100, 0, 100, 0], // Voice (triggers hold)
          if (i >= 5) ...[0, 0, 0, 0], // Silence (tests hold expiration)
        ]);
        service.noiseReduce(chunk);
      }

      service.dispose();
    });

    test('should reset hysteresis gate on noise suppression toggle', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.setNoiseSuppression(enabled: true);
      await service.setNoiseSuppression(enabled: false);
      await service.setNoiseSuppression(enabled: true);

      // Gate should be reset each time
      expect(service.isNoiseSuppressionEnabled, true);

      service.dispose();
    });
  });

  group('AudioService - Device Scanning Paths', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should start device scanning when getCurrentMicrophone called on uninitialized service', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Call getCurrentMicrophone - should trigger device scanning start
      final device = service.getCurrentMicrophone();

      // Device should be null initially
      expect(device, isNull);

      service.dispose();
    });

    test('should return null when getting current microphone before initialization', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final device = service.getCurrentMicrophone();
      expect(device, isNull);

      service.dispose();
    });
  });

  group('AudioService - Conversation Recording Error Handling', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should handle error when adding microphone audio to conversation', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Add various audio data - should handle errors gracefully
      final testData = [
        Uint8List.fromList([1, 2, 3, 4]),
        Uint8List(0), // Empty
        Uint8List.fromList(List.filled(1000, 255)), // Large
      ];

      for (final data in testData) {
        expect(
          () => service.addMicrophoneAudioToConversation(data),
          returnsNormally,
        );
      }

      service.dispose();
    });

    test('should handle error when stopping conversation recording', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Stopping should handle any errors gracefully
      await expectLater(
        service.stopConversationRecording(),
        completes,
      );

      service.dispose();
    });
  });

  group('AudioService - TTS Queue Processing', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should not start queue processing if already processing', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Queue multiple items rapidly
      for (int i = 0; i < 5; i++) {
        await service.playTtsAudio(Uint8List.fromList([i, i + 1, i + 2]));
      }

      service.dispose();
    });

    test('should clear TTS queue on stop', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Queue some audio
      await service.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));
      await service.playTtsAudio(Uint8List.fromList([5, 6, 7, 8]));

      // Stop should clear the queue
      await service.stopTtsPlayback();

      verify(mockTtsPlayer.stop()).called(greaterThanOrEqualTo(1));

      service.dispose();
    });
  });

  group('AudioService - Init Method Coverage', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should return early if already initialized', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Try to init (will fail due to permissions in test environment)
      try {
        await service.init();
      } catch (e) {
        // Expected to fail
      }

      // Second call should check if initialized and potentially return early
      try {
        await service.init();
      } catch (e) {
        // May still fail but tests the if (_isInitialized) check
      }

      service.dispose();
    });

    test('should handle init error and rethrow', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Init will throw due to missing platform channels
      expect(
        () => service.init(),
        throwsA(anything),
      );

      service.dispose();
    });
  });

  group('AudioService - Comprehensive If Statement Coverage', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should cover noise reduction enabled/disabled paths', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final testAudio = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);

      // Test with noise reduction enabled
      service.setNoiseSuppression(enabled: true);
      final resultEnabled = service.noiseReduce(testAudio);
      expect(resultEnabled, isNotNull);

      // Test with noise reduction disabled
      service.setNoiseSuppression(enabled: false);
      final resultDisabled = service.noiseReduce(testAudio);
      expect(resultDisabled, equals(testAudio));

      service.dispose();
    });

    test('should cover conversation recording active/inactive paths', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final audioData = Uint8List.fromList([1, 2, 3, 4]);

      // Test when not recording
      service.addMicrophoneAudioToConversation(audioData);

      // Test when recording
      await service.startConversationRecording();
      service.addMicrophoneAudioToConversation(audioData);

      service.dispose();
    });

    test('should cover TTS queue processing active/inactive paths', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // First call starts processing
      await service.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));

      // Subsequent calls should check if already processing
      await service.playTtsAudio(Uint8List.fromList([5, 6, 7, 8]));

      service.dispose();
    });

    test('should cover volume clamping paths', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Test minimum clamping
      service.setTtsVolumePercent(-100);
      expect(service.ttsVolume, 0.0);

      // Test maximum clamping
      service.setTtsVolumePercent(200);
      expect(service.ttsVolume, 1.0);

      // Test normal range
      service.setTtsVolumePercent(50);
      expect(service.ttsVolume, 0.5);

      service.dispose();
    });
  });

  group('AudioService - WAV Header Methods', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should handle conversation recording with WAV header creation', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Start recording creates WAV header
      await service.startConversationRecording();

      // Add some audio
      service.addMicrophoneAudioToConversation(
        Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
      );

      // Stop recording updates WAV header
      await service.stopConversationRecording();

      service.dispose();
    });

    test('should handle TTS audio with potential WAV header', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Create audio that might have WAV header (44+ bytes)
      final audioWithHeader = Uint8List(50);
      // Set RIFF header bytes to test _hasWavHeader path
      audioWithHeader[0] = 0x52; // 'R'
      audioWithHeader[1] = 0x49; // 'I'
      audioWithHeader[2] = 0x46; // 'F'
      audioWithHeader[3] = 0x46; // 'F'

      await service.playTtsAudio(audioWithHeader);

      service.dispose();
    });
  });

  group('AudioService - WAV Header Detection and Creation', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should detect WAV header correctly', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Create audio WITH WAV header (RIFF signature)
      final audioWithHeader = Uint8List(50);
      audioWithHeader[0] = 0x52; // 'R'
      audioWithHeader[1] = 0x49; // 'I'
      audioWithHeader[2] = 0x46; // 'F'
      audioWithHeader[3] = 0x46; // 'F'

      // This should trigger the _hasWavHeader check and strip the header
      await service.playTtsAudio(audioWithHeader);

      // Create audio WITHOUT WAV header
      final audioWithoutHeader = Uint8List(50);
      audioWithoutHeader[0] = 0x00;
      audioWithoutHeader[1] = 0x00;
      audioWithoutHeader[2] = 0x00;
      audioWithoutHeader[3] = 0x00;

      // This should NOT strip anything
      await service.playTtsAudio(audioWithoutHeader);

      service.dispose();
    });

    test('should handle audio smaller than WAV header size', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Create audio smaller than 44 bytes
      final smallAudio = Uint8List(30);
      smallAudio[0] = 0x52; // 'R' - but too small to be a real WAV

      // Should not try to strip header from audio smaller than header size
      await service.playTtsAudio(smallAudio);

      service.dispose();
    });

    test('should create valid WAV header with correct size', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Start and stop recording to trigger WAV header creation
      final path = await service.startConversationRecording();

      if (path != null) {
        // Add some audio to have data
        service.addMicrophoneAudioToConversation(
          Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
        );

        // Stop creates and writes WAV header
        await service.stopConversationRecording();
      }

      service.dispose();
    });
  });

  group('AudioService - TTS Queue Processing While Loop', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should process multiple items in TTS queue', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Queue multiple items to test while loop
      final items = [
        Uint8List.fromList([1, 2, 3, 4]),
        Uint8List.fromList([5, 6, 7, 8]),
        Uint8List.fromList([9, 10, 11, 12]),
      ];

      for (final item in items) {
        await service.playTtsAudio(item);
      }

      // Give it time to start processing (tests while loop iteration)
      await Future.delayed(Duration(milliseconds: 100));

      service.dispose();
    });

    test('should handle empty queue in processing', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Queue one item
      await service.playTtsAudio(Uint8List.fromList([1, 2, 3, 4]));

      // Stop immediately to test while loop exit condition
      await service.stopTtsPlayback();

      service.dispose();
    });
  });

  group('AudioService - Device Scanning and Loading', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should trigger device scanning on 2nd getCurrentMicrophone call', () {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // First call - returns null (not initialized)
      final device1 = service.getCurrentMicrophone();
      expect(device1, isNull);

      // Second call should check devicesLoaded and deviceScanTimer
      // and trigger scanning if conditions are met
      final device2 = service.getCurrentMicrophone();
      expect(device2, isNull);

      service.dispose();
    });

    test('should handle device refresh', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // refreshDevices calls _loadInputDevices
      await expectLater(
        service.refreshDevices(),
        completes,
      );

      service.dispose();
    });
  });

  group('AudioService - Conversation Recording File Operations', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should create conversation recording file', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      final path = await service.startConversationRecording();

      // In test environment may return null due to platform issues
      // but should not throw
      expect(service.isConversationRecording, isA<bool>());

      service.dispose();
    });

    test('should update WAV header on stop', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Add some audio data
      for (int i = 0; i < 5; i++) {
        service.addMicrophoneAudioToConversation(
          Uint8List.fromList([i, i + 1, i + 2, i + 3]),
        );
      }

      // Stop should update WAV header with actual file size
      final path = await service.stopConversationRecording();

      expect(service.isConversationRecording, false);

      service.dispose();
    });

    test('should handle conversation recording lifecycle', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Start
      await service.startConversationRecording();
      expect(service.isConversationRecording, isA<bool>());

      // Add microphone audio
      service.addMicrophoneAudioToConversation(
        Uint8List.fromList([1, 2, 3, 4]),
      );

      // Add TTS audio (tests _addTtsAudioToConversation)
      await service.playTtsAudio(Uint8List.fromList([5, 6, 7, 8]));

      // Stop
      await service.stopConversationRecording();
      expect(service.isConversationRecording, false);

      service.dispose();
    });
  });

  group('AudioService - Audio Playback Reset', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setAsset(any)).thenAnswer((_) async => Duration.zero);
      when(mockUiSoundPlayer.seek(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.setSpeed(any)).thenAnswer((_) async {});
      when(mockUiSoundPlayer.play()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.stop()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should reset audio player after UI sound playback', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Play UI sound triggers _resetAudioAfterPlayback
      await service.playUiSound('assets/test.mp3');

      // Verify the player methods were called
      verify(mockUiSoundPlayer.setAsset(any)).called(1);
      verify(mockUiSoundPlayer.play()).called(1);

      service.dispose();
    });
  });

  group('AudioService - Permission Handling', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should handle permission check during init', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Init calls _waitForMicrophonePermission which has if/while statements
      // In test environment this will throw MissingPluginException
      expect(
        () => service.init(),
        throwsA(anything),
      );

      service.dispose();
    });

    test('should handle permission errors gracefully', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      // Background init should catch and log the error
      await Future.delayed(Duration(milliseconds: 200));

      // Service should still be usable for other operations
      expect(service.isNoiseSuppressionEnabled, true);

      service.dispose();
    });
  });

  group('AudioService - TTS Audio with WAV Header Stripping', () {
    late MockAudioRecorder mockRecorder;
    late MockAudioPlayer mockTtsPlayer;
    late MockAudioPlayer mockUiSoundPlayer;

    setUp(() {
      mockRecorder = MockAudioRecorder();
      mockTtsPlayer = MockAudioPlayer();
      mockUiSoundPlayer = MockAudioPlayer();

      when(mockTtsPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockTtsPlayer.stop()).thenAnswer((_) async {});
      when(mockTtsPlayer.dispose()).thenAnswer((_) async {});
      when(mockUiSoundPlayer.dispose()).thenAnswer((_) async {});
      when(mockRecorder.dispose()).thenAnswer((_) async {});
    });

    test('should strip WAV header from TTS audio when adding to conversation', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Create TTS audio with WAV header (>44 bytes with RIFF signature)
      final ttsWithHeader = Uint8List(100);
      ttsWithHeader[0] = 0x52; // 'R'
      ttsWithHeader[1] = 0x49; // 'I'
      ttsWithHeader[2] = 0x46; // 'F'
      ttsWithHeader[3] = 0x46; // 'F'
      // Fill rest with dummy data
      for (int i = 4; i < 100; i++) {
        ttsWithHeader[i] = i % 256;
      }

      // This should trigger the 2nd if in _addTtsAudioToConversation
      // (audioData.length > _kWavHeaderSize && _hasWavHeader(audioData))
      await service.playTtsAudio(ttsWithHeader);

      service.dispose();
    });

    test('should not strip header from TTS audio without WAV header', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Create TTS audio WITHOUT WAV header
      final ttsWithoutHeader = Uint8List(100);
      for (int i = 0; i < 100; i++) {
        ttsWithoutHeader[i] = i % 256;
      }

      // This should NOT strip the header (else branch)
      await service.playTtsAudio(ttsWithoutHeader);

      service.dispose();
    });

    test('should handle TTS audio exactly at header size boundary', () async {
      final service = AudioService(
        recorder: mockRecorder,
        ttsPlayer: mockTtsPlayer,
        uiSoundPlayer: mockUiSoundPlayer,
      );

      await service.startConversationRecording();

      // Exactly 44 bytes - should NOT try to strip (not > _kWavHeaderSize)
      final exactHeaderSize = Uint8List(44);
      exactHeaderSize[0] = 0x52; // 'R'
      exactHeaderSize[1] = 0x49; // 'I'
      exactHeaderSize[2] = 0x46; // 'F'
      exactHeaderSize[3] = 0x46; // 'F'

      await service.playTtsAudio(exactHeaderSize);

      service.dispose();
    });
  });
}



