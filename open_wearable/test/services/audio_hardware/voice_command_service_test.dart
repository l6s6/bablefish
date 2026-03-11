import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/voice_commands.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/voice_command_service.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/user_settings_storage_service.dart';
import 'package:record/record.dart';

import 'voice_command_service_test.mocks.dart';

@GenerateMocks([
  AudioRecorder,
  AudioService,
  UserSettingsStorageService,
  http.Client,
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VoiceCommandService - Keyword Conversion', () {
    late VoiceCommandService service;
    late MockAudioService mockAudioService;
    late MockAudioRecorder mockAudioRecorder;

    setUp(() {
      // Setup mocks
      mockAudioService = MockAudioService();
      mockAudioRecorder = MockAudioRecorder();

      // Configure mock behaviors
      when(mockAudioService.isInitialized).thenReturn(true);
      when(mockAudioService.getCurrentMicrophone()).thenReturn(null);
      when(mockAudioService.noiseReduce(any)).thenAnswer((inv) {
        return inv.positionalArguments[0] as Uint8List;
      });

      // Create service with injected mocks (no platform channels needed!)
      service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );
    });

    tearDown(() {
      service.dispose();
    });

    test('should convert voice command keyword to enum', () {
      final createRoom = service.voiceCommandFromKeyword('create room');
      expect(createRoom, VoiceCommands.createRoom);

      final joinRoom = service.voiceCommandFromKeyword('join room');
      expect(joinRoom, VoiceCommands.joinRoom);
    });

    test('should handle voice command aliases', () {
      // Test alias: "great room" -> createRoom
      final greatRoom = service.voiceCommandFromKeyword('great room');
      expect(greatRoom, VoiceCommands.createRoom);

      // Test alias: "joy room" -> joinRoom
      final joyRoom = service.voiceCommandFromKeyword('joy room');
      expect(joyRoom, VoiceCommands.joinRoom);
    });

    test('should return null for unknown voice command', () {
      final unknown = service.voiceCommandFromKeyword('unknown command');
      expect(unknown, isNull);
    });

    test('should convert room code keyword to enum', () {
      final london = service.roomCodeFromKeyword('london');
      expect(london, RoomCodes.london);

      final paris = service.roomCodeFromKeyword('paris');
      expect(paris, RoomCodes.paris);

      final tokyo = service.roomCodeFromKeyword('tokyo');
      expect(tokyo, RoomCodes.tokyo);
    });

    test('should handle multi-word room codes', () {
      final newYork = service.roomCodeFromKeyword('new york');
      expect(newYork, RoomCodes.newYork);

      final losAngeles = service.roomCodeFromKeyword('los angeles');
      expect(losAngeles, RoomCodes.losAngeles);

      final mexicoCity = service.roomCodeFromKeyword('mexico city');
      expect(mexicoCity, RoomCodes.mexicoCity);
    });

    test('should return null for unknown room code', () {
      final unknown = service.roomCodeFromKeyword('atlantis');
      expect(unknown, isNull);
    });

    test('should handle case insensitive keywords', () {
      final createUpper = service.voiceCommandFromKeyword('CREATE ROOM');
      expect(createUpper, VoiceCommands.createRoom);

      final londonUpper = service.roomCodeFromKeyword('LONDON');
      expect(londonUpper, RoomCodes.london);
    });

    test('should handle keywords with extra whitespace', () {
      final createSpaces = service.voiceCommandFromKeyword('  create room  ');
      expect(createSpaces, VoiceCommands.createRoom);

      final londonSpaces = service.roomCodeFromKeyword('  london  ');
      expect(londonSpaces, RoomCodes.london);
    });

    test('should recognize all "create room" aliases', () {
      final createAliases = [
        'create room',
        'great room',
        'crate room',
        'create zoom',
        'great zoom',
        'create vroom',
      ];

      for (final alias in createAliases) {
        final result = service.voiceCommandFromKeyword(alias);
        expect(result, VoiceCommands.createRoom,
            reason: 'Failed to recognize: $alias');
      }
    });

    test('should recognize all "join room" aliases', () {
      final joinAliases = [
        'join room',
        'joy room',
        'join zoom',
        'joy zoom',
        'join vroom',
      ];

      for (final alias in joinAliases) {
        final result = service.voiceCommandFromKeyword(alias);
        expect(result, VoiceCommands.joinRoom,
            reason: 'Failed to recognize: $alias');
      }
    });

    test('should dispose without errors', () {
      // Verify dispose works correctly
      expect(() => service.dispose(), returnsNormally);
    });
  });

  group('VoiceCommands Enum', () {
    test('should have correct number of commands', () {
      expect(VoiceCommands.values.length, 2);
    });

    test('should generate all keyword combinations', () {
      final allKeywords = VoiceCommands.getAllKeywords();

      // Should have multiple combinations (prefixes x suffixes for each command)
      expect(allKeywords.length, greaterThan(100));

      // Check some expected combinations exist
      expect(allKeywords, contains('create room'));
      expect(allKeywords, contains('join room'));
      expect(allKeywords, contains('great zoom'));
      expect(allKeywords, contains('joy vroom'));
    });

    test('should provide all keywords for createRoom command', () {
      final createKeywords = VoiceCommands.createRoom.allKeywords;

      expect(createKeywords, contains('create room'));
      expect(createKeywords, contains('great room'));
      expect(createKeywords, contains('crate room'));
      expect(createKeywords, contains('create zoom'));
    });

    test('should provide all keywords for joinRoom command', () {
      final joinKeywords = VoiceCommands.joinRoom.allKeywords;

      expect(joinKeywords, contains('join room'));
      expect(joinKeywords, contains('joy room'));
      expect(joinKeywords, contains('join zoom'));
    });
  });

  group('RoomCodes Enum', () {
    test('should have diverse city names from all continents', () {
      final roomCodes = RoomCodes.values;

      // Should have a good number of diverse room codes (currently 42)
      expect(roomCodes.length, greaterThanOrEqualTo(40));
      expect(roomCodes.length, 42);

      // Check representation from different continents
      expect(roomCodes, contains(RoomCodes.london)); // Europe
      expect(roomCodes, contains(RoomCodes.newYork)); // Americas
      expect(roomCodes, contains(RoomCodes.tokyo)); // Asia
      expect(roomCodes, contains(RoomCodes.cairo)); // Africa
      expect(roomCodes, contains(RoomCodes.sydney)); // Oceania
    });

    test('should have unique city names', () {
      final roomCodes = RoomCodes.values;
      final names = roomCodes.map((code) => code.name).toSet();

      expect(names.length, roomCodes.length);
    });
  });
}
