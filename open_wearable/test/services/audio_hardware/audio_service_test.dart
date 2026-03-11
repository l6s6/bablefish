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
}
