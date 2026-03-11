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

  group('VoiceCommandService - Error Handling', () {
    late MockAudioService mockAudioService;
    late MockAudioRecorder mockAudioRecorder;

    setUp(() {
      mockAudioService = MockAudioService();
      mockAudioRecorder = MockAudioRecorder();

      when(mockAudioService.isInitialized).thenReturn(true);
      when(mockAudioService.getCurrentMicrophone()).thenReturn(null);
      when(mockAudioService.noiseReduce(any)).thenAnswer((inv) {
        return inv.positionalArguments[0] as Uint8List;
      });
    });

    test('should handle null keywords gracefully', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      final result = service.voiceCommandFromKeyword('');
      expect(result, null);

      service.dispose();
    });

    test('should handle whitespace-only keywords', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      final result = service.voiceCommandFromKeyword('   ');
      expect(result, null);

      service.dispose();
    });

    test('should handle very long keywords', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      final longKeyword = 'this is a very long keyword that should not match ' * 10;
      final result = service.voiceCommandFromKeyword(longKeyword);
      expect(result, null);

      service.dispose();
    });

    test('should handle special characters in keywords', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      final result1 = service.voiceCommandFromKeyword('create@room#');
      expect(result1, null);

      final result2 = service.voiceCommandFromKeyword('join-room!');
      expect(result2, null);

      service.dispose();
    });

    test('should handle numbers in keywords', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      final result = service.voiceCommandFromKeyword('create room 123');
      expect(result, null);

      service.dispose();
    });
  });

  group('VoiceCommandService - Edge Cases', () {
    late MockAudioService mockAudioService;
    late MockAudioRecorder mockAudioRecorder;

    setUp(() {
      mockAudioService = MockAudioService();
      mockAudioRecorder = MockAudioRecorder();

      when(mockAudioService.isInitialized).thenReturn(true);
      when(mockAudioService.getCurrentMicrophone()).thenReturn(null);
      when(mockAudioService.noiseReduce(any)).thenAnswer((inv) {
        return inv.positionalArguments[0] as Uint8List;
      });
    });

    test('should handle mixed case with punctuation', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      final result1 = service.voiceCommandFromKeyword('CREATE ROOM.');
      expect(result1, null); // Punctuation not handled in normalization

      final result2 = service.roomCodeFromKeyword('LONDON,');
      expect(result2, null); // Punctuation not handled

      service.dispose();
    });

    test('should handle partial matches correctly', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      // Partial matches should not work
      final result1 = service.voiceCommandFromKeyword('create');
      expect(result1, null);

      final result2 = service.voiceCommandFromKeyword('room');
      expect(result2, null);

      service.dispose();
    });

    test('should handle room codes with different capitalizations', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      expect(service.roomCodeFromKeyword('London'), RoomCodes.london);
      expect(service.roomCodeFromKeyword('PARIS'), RoomCodes.paris);
      expect(service.roomCodeFromKeyword('ToKyO'), RoomCodes.tokyo);
      expect(service.roomCodeFromKeyword('new YORK'), RoomCodes.newYork);
      expect(service.roomCodeFromKeyword('LOS angeles'), RoomCodes.losAngeles);

      service.dispose();
    });

    test('should handle all room codes correctly', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      // Test a sampling of room codes from the actual enum
      final testCases = {
        'amsterdam': RoomCodes.amsterdam,
        'athens': RoomCodes.athens,
        'berlin': RoomCodes.berlin,
        'brussels': RoomCodes.brussels,
        'budapest': RoomCodes.budapest,
        'dublin': RoomCodes.dublin,
        'hamburg': RoomCodes.hamburg,
        'helsinki': RoomCodes.helsinki,
        'lisbon': RoomCodes.lisbon,
        'london': RoomCodes.london,
        'madrid': RoomCodes.madrid,
        'moscow': RoomCodes.moscow,
        'munich': RoomCodes.munich,
        'oslo': RoomCodes.oslo,
        'paris': RoomCodes.paris,
        'stockholm': RoomCodes.stockholm,
        'vienna': RoomCodes.vienna,
        'zurich': RoomCodes.zurich,
        'heidelberg': RoomCodes.heidelberg,
        'chicago': RoomCodes.chicago,
        'havana': RoomCodes.havana,
        'lima': RoomCodes.lima,
        'los angeles': RoomCodes.losAngeles,
        'mexico city': RoomCodes.mexicoCity,
        'new york': RoomCodes.newYork,
        'rio': RoomCodes.rio,
        'santiago': RoomCodes.santiago,
        'toronto': RoomCodes.toronto,
        'washington': RoomCodes.washington,
        'bangkok': RoomCodes.bangkok,
        'dubai': RoomCodes.dubai,
        'istanbul': RoomCodes.istanbul,
        'jakarta': RoomCodes.jakarta,
        'mumbai': RoomCodes.mumbai,
        'singapore': RoomCodes.singapore,
        'tokyo': RoomCodes.tokyo,
        'cairo': RoomCodes.cairo,
        'lagos': RoomCodes.lagos,
        'nairobi': RoomCodes.nairobi,
        'auckland': RoomCodes.auckland,
        'melbourne': RoomCodes.melbourne,
        'sydney': RoomCodes.sydney,
      };

      for (final entry in testCases.entries) {
        final result = service.roomCodeFromKeyword(entry.key);
        expect(result, entry.value,
            reason: 'Failed to match "${entry.key}" to ${entry.value}');
      }

      service.dispose();
    });

    test('should not match similar but different room names', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      // These should NOT match
      expect(service.roomCodeFromKeyword('londonderry'), null);
      expect(service.roomCodeFromKeyword('new orleans'), null);
      expect(service.roomCodeFromKeyword('york'), null);
      expect(service.roomCodeFromKeyword('angeles'), null);

      service.dispose();
    });

    test('should handle consecutive spaces in room codes', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      // Multiple consecutive spaces are NOT normalized in the current implementation
      // So these should NOT match and return null
      expect(service.roomCodeFromKeyword('new    york'), null);
      expect(service.roomCodeFromKeyword('los     angeles'), null);

      // Single spaces work correctly
      expect(service.roomCodeFromKeyword('new york'), RoomCodes.newYork);
      expect(service.roomCodeFromKeyword('los angeles'), RoomCodes.losAngeles);

      service.dispose();
    });

    test('should handle tabs and other whitespace', () {
      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      expect(service.voiceCommandFromKeyword('\tcreate room\t'),
          VoiceCommands.createRoom);
      expect(service.voiceCommandFromKeyword('\njoin room\n'),
          VoiceCommands.joinRoom);
      expect(service.roomCodeFromKeyword('\tlondon\n'), RoomCodes.london);

      service.dispose();
    });
  });

  group('VoiceCommandService - Multiple Disposals', () {
    test('should handle multiple dispose calls safely', () {
      final mockAudioService = MockAudioService();
      final mockAudioRecorder = MockAudioRecorder();

      when(mockAudioService.isInitialized).thenReturn(true);
      when(mockAudioService.getCurrentMicrophone()).thenReturn(null);
      when(mockAudioService.noiseReduce(any)).thenAnswer((inv) {
        return inv.positionalArguments[0] as Uint8List;
      });

      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      // Should not throw on multiple disposals
      expect(() => service.dispose(), returnsNormally);
      expect(() => service.dispose(), returnsNormally);
      expect(() => service.dispose(), returnsNormally);
    });
  });

  group('VoiceCommandService - Initialization', () {
    test('should initialize service on construction', () {
      final mockAudioService = MockAudioService();
      final mockAudioRecorder = MockAudioRecorder();

      when(mockAudioService.isInitialized).thenReturn(true);
      when(mockAudioService.getCurrentMicrophone()).thenReturn(null);
      when(mockAudioService.noiseReduce(any)).thenAnswer((inv) {
        return inv.positionalArguments[0] as Uint8List;
      });

      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      // Service should be created successfully
      expect(service, isNotNull);

      service.dispose();
    });

    test('should build voice command keywords on initialization', () {
      final mockAudioService = MockAudioService();
      final mockAudioRecorder = MockAudioRecorder();

      when(mockAudioService.isInitialized).thenReturn(true);
      when(mockAudioService.getCurrentMicrophone()).thenReturn(null);
      when(mockAudioService.noiseReduce(any)).thenAnswer((inv) {
        return inv.positionalArguments[0] as Uint8List;
      });

      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      // Verify keywords are loaded by testing conversions
      expect(service.voiceCommandFromKeyword('create room'),
          VoiceCommands.createRoom);
      expect(service.voiceCommandFromKeyword('join room'),
          VoiceCommands.joinRoom);

      service.dispose();
    });

    test('should build room code keywords on initialization', () {
      final mockAudioService = MockAudioService();
      final mockAudioRecorder = MockAudioRecorder();

      when(mockAudioService.isInitialized).thenReturn(true);
      when(mockAudioService.getCurrentMicrophone()).thenReturn(null);
      when(mockAudioService.noiseReduce(any)).thenAnswer((inv) {
        return inv.positionalArguments[0] as Uint8List;
      });

      final service = VoiceCommandService(
        audioService: mockAudioService,
        recorder: mockAudioRecorder,
      );

      // Verify room codes are loaded
      expect(service.roomCodeFromKeyword('london'), RoomCodes.london);
      expect(service.roomCodeFromKeyword('paris'), RoomCodes.paris);
      expect(service.roomCodeFromKeyword('tokyo'), RoomCodes.tokyo);

      service.dispose();
    });
  });
}
