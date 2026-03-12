import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:open_wearable/apps/bablefish/model/voice_commands.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/voice_command_service.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/voice_command_view_model.dart';

class MockVoiceCommandService extends Mock implements VoiceCommandService {}
class MockEarableService extends Mock implements EarableService {}
class MockAudioService extends Mock implements AudioService {}

void main() {
  late VoiceCommandViewModel viewModel;
  late MockVoiceCommandService mockVoiceService;
  late MockEarableService mockEarableService;
  late MockAudioService mockAudioService;

  setUp(() {
    mockVoiceService = MockVoiceCommandService();
    mockEarableService = MockEarableService();
    mockAudioService = MockAudioService();

    viewModel = VoiceCommandViewModel(
      voiceCommandService: mockVoiceService,
      earableService: mockEarableService,
      audioService: mockAudioService,
    );

    // Default stub for UI sounds to prevent tests from failing on audio calls
    when(() => mockAudioService.playUiSound(any())).thenAnswer((_) async {});
  });

  group('VoiceCommandViewModel - Initialization', () {
    test('should have correct initial state', () {
      expect(viewModel.isListening, isFalse);
      expect(viewModel.isWaitingForRoomCode, isFalse);
      expect(viewModel.lastCommand, isEmpty);
    });
  });

  group('VoiceCommandViewModel - startListening (Create Room Flow)', () {
    test('should trigger createRoom callback when "create room" is recognized', () async {
      bool createRoomCalled = false;
      viewModel.setRoomOperationCallbacks(
        createRoom: () => createRoomCalled = true,
      );

      // Mock sequence: 1. Recognize keyword, 2. Convert to enum
      when(() => mockVoiceService.listenForVoiceCommand(maxTimeout: any(named: 'maxTimeout')))
          .thenAnswer((_) async => 'create room');
      when(() => mockVoiceService.voiceCommandFromKeyword('create room'))
          .thenReturn(VoiceCommands.createRoom);

      await viewModel.startListening();

      expect(createRoomCalled, isTrue);
      expect(viewModel.lastCommand, 'create room');
      expect(viewModel.isListening, isFalse);
      
      // Verify audio feedback (start and end sound)
      verify(() => mockAudioService.playUiSound(any())).called(2);
    });

    test('should handle unknown keywords gracefully', () async {
      when(() => mockVoiceService.listenForVoiceCommand(maxTimeout: any(named: 'maxTimeout')))
          .thenAnswer((_) async => 'banana');
      when(() => mockVoiceService.voiceCommandFromKeyword('banana'))
          .thenReturn(null);

      await viewModel.startListening();

      expect(viewModel.isListening, isFalse);
      // Verify end sound was played for feedback
      verify(() => mockAudioService.playUiSound(
        'lib/apps/bablefish/assets/sounds/voice_command_end_sound.mp3'
      )).called(1);
    });
  });

  group('VoiceCommandViewModel - Join Room Flow', () {
    test('should listen for room code after "join room" and trigger callback', () async {
      String? resultRoomCode;
      viewModel.setRoomOperationCallbacks(
        joinRoom: (code) => resultRoomCode = code,
      );

      // 1. Mock first stage: "join room" detected
      when(() => mockVoiceService.listenForVoiceCommand(maxTimeout: any(named: 'maxTimeout')))
          .thenAnswer((_) async => 'join room');
      when(() => mockVoiceService.voiceCommandFromKeyword('join room'))
          .thenReturn(VoiceCommands.joinRoom);

      // 2. Mock second stage: "london" detected
      when(() => mockVoiceService.listenForRoomCode(maxTimeout: any(named: 'maxTimeout')))
          .thenAnswer((_) async => 'london');
      when(() => mockVoiceService.roomCodeFromKeyword('london'))
          .thenReturn(RoomCodes.london);

      await viewModel.startListening();

      expect(resultRoomCode, 'london');
      expect(viewModel.isWaitingForRoomCode, isFalse);
      
      // Verify start sound was played twice (initial and before room code)
      verify(() => mockAudioService.playUiSound(
        'lib/apps/bablefish/assets/sounds/voice_command_start_sound.mp3'
      )).called(2);
    });

    test('should cleanup state when room code recognition fails (timeout)', () async {
      when(() => mockVoiceService.listenForVoiceCommand(maxTimeout: any(named: 'maxTimeout')))
          .thenAnswer((_) async => 'join room');
      when(() => mockVoiceService.voiceCommandFromKeyword('join room'))
          .thenReturn(VoiceCommands.joinRoom);
      
      // Simulate timeout for room code
      when(() => mockVoiceService.listenForRoomCode(maxTimeout: any(named: 'maxTimeout')))
          .thenAnswer((_) async => null);

      await viewModel.startListening();

      expect(viewModel.isWaitingForRoomCode, isFalse);
      verify(() => mockAudioService.playUiSound(
        'lib/apps/bablefish/assets/sounds/voice_command_end_sound.mp3'
      )).called(2); // One after "join room", one after timeout
    });
  });

group('VoiceCommandViewModel - Control & Safety', () {
    test('should prevent concurrent listening sessions', () async {
      final completer = Completer<String?>();
      
      when(() => mockVoiceService.listenForVoiceCommand(maxTimeout: any(named: 'maxTimeout')))
          .thenAnswer((_) => completer.future);

      // Start the first call. IMPORTANT: We don't 'await' here yet!
      // We just trigger the future.
      final firstCall = viewModel.startListening();

      // Give the event loop a millisecond to process the start of the method
      await Future.delayed(Duration.zero);
      
      expect(viewModel.isListening, isTrue, reason: 'Should be listening after first call');

      // Now call it a second time. This should return immediately because of the "if (_isListening)" check.
      await viewModel.startListening();

      // Verify that the service was only called once total
      verify(() => mockVoiceService.listenForVoiceCommand(maxTimeout: any(named: 'maxTimeout'))).called(1);

      // Clean up: finish the first call
      completer.complete(null);
      await firstCall;
    });

    test('stopListening should cancel service and reset flags', () async {
      final completer = Completer<String?>();
      when(() => mockVoiceService.listenForVoiceCommand(maxTimeout: any(named: 'maxTimeout')))
          .thenAnswer((_) => completer.future);
      when(() => mockVoiceService.cancelListening()).thenAnswer((_) async {});

      // Start listening
      final firstCall = viewModel.startListening();
      await Future.delayed(Duration.zero);
      expect(viewModel.isListening, isTrue);

      // Act: stop it
      await viewModel.stopListening();
      
      // Resolve the original future (since cancel usually makes the listener return null)
      completer.complete(null);
      await firstCall;

      // Assert
      expect(viewModel.isListening, isFalse);
      verify(() => mockVoiceService.cancelListening()).called(1);
    });
  });
   group('VoiceCommandViewModel - Getter Tests', () {
    test('getters should return the injected services', () {
      expect(viewModel.voiceCommandService, equals(mockVoiceService));
      expect(viewModel.earableService, equals(mockEarableService));
      expect(viewModel.audioService, equals(mockAudioService));
    });
  });

  group('VoiceCommandViewModel - Error Handling', () {
    test('should handle error when starting voice command fails', () async {
      // Simuliere Fehler in listenForVoiceCommand
      when(() => mockVoiceService.listenForVoiceCommand(
        maxTimeout: any(named: 'maxTimeout')
      )).thenThrow(Exception('Service unavailable'));

      await viewModel.startListening();

      expect(viewModel.isListening, isFalse);
      // Verify that state is cleaned up
      verify(() => mockAudioService.playUiSound(any())).called(1); // Start sound still played
    });

    test('should handle error when listening for room code fails', () async {
      viewModel.setRoomOperationCallbacks(
        joinRoom: (code) => fail('Should not call joinRoom on error'),
      );

      // Erste Stufe erfolgreich
      when(() => mockVoiceService.listenForVoiceCommand(
        maxTimeout: any(named: 'maxTimeout')
      )).thenAnswer((_) async => 'join room');
      when(() => mockVoiceService.voiceCommandFromKeyword('join room'))
          .thenReturn(VoiceCommands.joinRoom);

      // Zweite Stufe wirft Fehler
      when(() => mockVoiceService.listenForRoomCode(
        maxTimeout: any(named: 'maxTimeout')
      )).thenThrow(Exception('Microphone error'));

      await viewModel.startListening();

      expect(viewModel.isWaitingForRoomCode, isFalse);
    });

    test('should handle error when stopping listening', () async {
      // Simuliere, dass gerade gelauscht wird
      final completer = Completer<String?>();
      when(() => mockVoiceService.listenForVoiceCommand(
        maxTimeout: any(named: 'maxTimeout')
      )).thenAnswer((_) => completer.future);
      
      // Start listening without awaiting completion
      unawaited(viewModel.startListening());
      await Future.delayed(Duration.zero);
      
      // Stop listening mit Fehler
      when(() => mockVoiceService.cancelListening())
          .thenThrow(Exception('Cancel failed'));
      
      // Sollte keinen Fehler werfen
      await viewModel.stopListening();
      
      // State sollte trotzdem zurückgesetzt sein
      expect(viewModel.isListening, isFalse);
    });

    test('should handle error when playing start sound', () async {
      when(() => mockAudioService.playUiSound(any()))
          .thenThrow(Exception('Audio error'));
      
      when(() => mockVoiceService.listenForVoiceCommand(
        maxTimeout: any(named: 'maxTimeout')
      )).thenAnswer((_) async => null);

      await viewModel.startListening();

      // Sollte trotz Audio-Fehler weiter funktionieren
      expect(viewModel.isListening, isFalse);
    });

    test('onVoiceCommandTimeout should handle errors gracefully', () async {
      when(() => mockAudioService.playUiSound(any()))
          .thenThrow(Exception('Audio error'));

      // Sollte keinen Fehler werfen
      await viewModel.onVoiceCommandTimeout();

      expect(viewModel.isListening, isFalse);
      expect(viewModel.isWaitingForRoomCode, isFalse);
    });
  });

  group('VoiceCommandViewModel - Edge Cases', () {
    test('should handle join room without callback set', () async {
      // Kein Callback gesetzt!
      
      when(() => mockVoiceService.listenForVoiceCommand(
        maxTimeout: any(named: 'maxTimeout')
      )).thenAnswer((_) async => 'join room');
      when(() => mockVoiceService.voiceCommandFromKeyword('join room'))
          .thenReturn(VoiceCommands.joinRoom);
      
      when(() => mockVoiceService.listenForRoomCode(
        maxTimeout: any(named: 'maxTimeout')
      )).thenAnswer((_) async => 'london');
      when(() => mockVoiceService.roomCodeFromKeyword('london'))
          .thenReturn(RoomCodes.london);

      await viewModel.startListening();

      // Sollte keinen Fehler werfen, obwohl kein Callback
      expect(viewModel.isWaitingForRoomCode, isFalse);
    });

    test('should handle invalid room code keyword', () async {
      viewModel.setRoomOperationCallbacks(
        joinRoom: (code) => fail('Should not call joinRoom with invalid code'),
      );

      when(() => mockVoiceService.listenForVoiceCommand(
        maxTimeout: any(named: 'maxTimeout')
      )).thenAnswer((_) async => 'join room');
      when(() => mockVoiceService.voiceCommandFromKeyword('join room'))
          .thenReturn(VoiceCommands.joinRoom);
      
      // Ungültiger Raumcode
      when(() => mockVoiceService.listenForRoomCode(
        maxTimeout: any(named: 'maxTimeout')
      )).thenAnswer((_) async => 'invalid_city');
      when(() => mockVoiceService.roomCodeFromKeyword('invalid_city'))
          .thenReturn(null);

      await viewModel.startListening();

      expect(viewModel.isWaitingForRoomCode, isFalse);
      verify(() => mockAudioService.playUiSound(
        'lib/apps/bablefish/assets/sounds/voice_command_end_sound.mp3'
      )).called(2); // Nach join room und nach invalid code
    });

test('resetCommand should clear lastCommand', () async {
  // Erst ein Kommando ausführen, um lastCommand zu setzen
  bool createRoomCalled = false;
  viewModel.setRoomOperationCallbacks(
    createRoom: () {
      createRoomCalled = true; // Jetzt wird die Variable verwendet!
    },
  );

  when(() => mockVoiceService.listenForVoiceCommand(
    maxTimeout: any(named: 'maxTimeout')
  )).thenAnswer((_) async => 'create room');
  when(() => mockVoiceService.voiceCommandFromKeyword('create room'))
      .thenReturn(VoiceCommands.createRoom);

  await viewModel.startListening();
  expect(viewModel.lastCommand, 'create room');
  expect(createRoomCalled, isTrue); // Hier wird sie auch verwendet!
  
  // Dann reset testen
  viewModel.resetCommand();
  expect(viewModel.lastCommand, isEmpty);
});
  });

}
