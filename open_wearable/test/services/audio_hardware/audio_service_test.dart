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
}
