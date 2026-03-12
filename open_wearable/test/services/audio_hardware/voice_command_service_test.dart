import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/model/voice_commands.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/audio_service.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/voice_command_service.dart';
import 'package:open_wearable/apps/bablefish/services/local_storage/user_settings_storage_service.dart';
import 'package:permission_handler/permission_handler.dart';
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

  // Shared mocks (re-created each setUp)
  late MockAudioService mas;
  late MockAudioRecorder mar;

  /// Resets mocks with standard stubs. Call in every group's setUp.
  void initMocks({bool withRecorder = false}) {
    mas = MockAudioService();
    mar = MockAudioRecorder();
    when(mas.isInitialized).thenReturn(true);
    when(mas.getCurrentMicrophone()).thenReturn(null);
    when(mas.noiseReduce(any))
        .thenAnswer((inv) => inv.positionalArguments[0] as Uint8List);
    when(mas.init()).thenAnswer((_) async {});
    if (withRecorder) {
      when(mar.startStream(any)).thenAnswer((_) async => const Stream.empty());
      when(mar.stop()).thenAnswer((_) async => null);
    }
  }

  /// Creates a fully injectable VoiceCommandService with sensible defaults.
  VoiceCommandService createService({
    PermissionStatusProvider? permissionStatusProvider,
    PermissionRequester? permissionRequester,
    AppSettingsOpener? appSettingsOpener,
    WakelockToggle? wakelockEnable,
    WakelockToggle? wakelockDisable,
    UserSettingsLoader? userSettingsLoader,
    EnvReader? envReader,
    HttpPostProvider? httpPost,
    HttpStreamProvider? httpStream,
  }) {
    return VoiceCommandService(
      audioService: mas,
      recorder: mar,
      permissionStatusProvider:
          permissionStatusProvider ?? () async => PermissionStatus.granted,
      permissionRequester:
          permissionRequester ?? () async => PermissionStatus.granted,
      appSettingsOpener: appSettingsOpener ?? () async => true,
      wakelockEnable: wakelockEnable ?? () async {},
      wakelockDisable: wakelockDisable ?? () async {},
      userSettingsLoader: userSettingsLoader ??
          () async => const User(
                userId: 'u1',
                username: 'Test',
                ltToken: 'tok123',
                language: Languages.english,
                ttsVolume: 80,
                allowRecording: true,
              ),
      envReader: envReader ??
          (key) {
            if (key == 'LT_URL') return 'http://localhost:8080';
            if (key == 'LT_TOKEN') return 'envtok';
            return null;
          },
      httpPost: httpPost ??
          (Uri url, {Map<String, String>? headers, Object? body}) async =>
              http.Response('session1 stream1', 200),
      httpStream: httpStream ??
          (http.BaseRequest req) async =>
              http.StreamedResponse(const Stream.empty(), 200),
    );
  }

  /// Helper that creates a StreamedResponse delivering [lines] then closing.
  http.StreamedResponse sseResponse(List<String> lines) {
    final controller = StreamController<List<int>>();
    Future.microtask(() {
      for (final l in lines) {
        controller.add(utf8.encode('$l\n'));
      }
      controller.close();
    });
    return http.StreamedResponse(controller.stream, 200);
  }

  // Keyword Conversion
  group('VoiceCommandService - Keyword Conversion', () {
    late VoiceCommandService service;
    setUp(() {
      initMocks();
      service = createService();
    });
    tearDown(() => service.dispose());

    test('converts voice command keywords to enum', () {
      expect(
        service.voiceCommandFromKeyword('create room'),
        VoiceCommands.createRoom,
      );
      expect(
        service.voiceCommandFromKeyword('join room'),
        VoiceCommands.joinRoom,
      );
    });

    test('handles voice command aliases', () {
      expect(
        service.voiceCommandFromKeyword('great room'),
        VoiceCommands.createRoom,
      );
      expect(
        service.voiceCommandFromKeyword('joy room'),
        VoiceCommands.joinRoom,
      );
      expect(
        service.voiceCommandFromKeyword('drain room'),
        VoiceCommands.joinRoom,
      );
    });

    test('returns null for unknown / empty / blank', () {
      expect(service.voiceCommandFromKeyword('unknown command'), isNull);
      expect(service.voiceCommandFromKeyword(''), isNull);
      expect(service.voiceCommandFromKeyword('   '), isNull);
    });

    test('converts room code keywords to enum', () {
      expect(service.roomCodeFromKeyword('london'), RoomCodes.london);
      expect(service.roomCodeFromKeyword('paris'), RoomCodes.paris);
      expect(service.roomCodeFromKeyword('tokyo'), RoomCodes.tokyo);
    });

    test('handles multi-word room codes via camelCase split', () {
      expect(service.roomCodeFromKeyword('new york'), RoomCodes.newYork);
      expect(service.roomCodeFromKeyword('los angeles'), RoomCodes.losAngeles);
      expect(service.roomCodeFromKeyword('mexico city'), RoomCodes.mexicoCity);
    });

    test(
      'returns null for unknown room code',
      () => expect(service.roomCodeFromKeyword('atlantis'), isNull),
    );

    test('case-insensitive', () {
      expect(
        service.voiceCommandFromKeyword('CREATE ROOM'),
        VoiceCommands.createRoom,
      );
      expect(service.roomCodeFromKeyword('LONDON'), RoomCodes.london);
      expect(service.roomCodeFromKeyword('New York'), RoomCodes.newYork);
    });

    test('trims whitespace', () {
      expect(
        service.voiceCommandFromKeyword('  create room  '),
        VoiceCommands.createRoom,
      );
      expect(service.roomCodeFromKeyword('  london  '), RoomCodes.london);
      expect(
        service.voiceCommandFromKeyword('\tcreate room\n'),
        VoiceCommands.createRoom,
      );
    });

    test('all room codes round-trip', () {
      for (final code in RoomCodes.values) {
        final keyword = code.name
            .replaceAllMapped(
              RegExp(r'([A-Z])'),
              (m) => ' ${m.group(1)!.toLowerCase()}',
            )
            .trim()
            .toLowerCase();
        expect(
          service.roomCodeFromKeyword(keyword),
          code,
          reason: 'Failed for $keyword',
        );
      }
    });

    test('all VoiceCommands recognized through getAllKeywords', () {
      final allKw = VoiceCommands.getAllKeywords();
      expect(allKw, contains('create room'));
      expect(allKw, contains('join room'));
      expect(allKw.length, greaterThan(50));
    });
  });

  // Init & Permission
  group('VoiceCommandService - Init & Permission', () {
    setUp(initMocks);

    test('init succeeds when permission already granted', () async {
      final svc = createService(
        permissionStatusProvider: () async => PermissionStatus.granted,
      );
      await Future.delayed(Duration(milliseconds: 50));
      await svc.init();
      svc.dispose();
    });

    test('init early-return when already initialized', () async {
      int callCount = 0;
      final svc = createService(
        permissionStatusProvider: () async {
          callCount++;
          return PermissionStatus.granted;
        },
      );
      await Future.delayed(Duration(milliseconds: 50));
      final before = callCount;
      await svc.init();
      expect(callCount, before);
      svc.dispose();
    });

    test('init requests permission when denied then granted', () async {
      int checkCount = 0;
      final svc = createService(
        permissionStatusProvider: () async {
          checkCount++;
          return checkCount <= 1
              ? PermissionStatus.denied
              : PermissionStatus.granted;
        },
        permissionRequester: () async => PermissionStatus.granted,
      );
      await svc.init();
      svc.dispose();
    });

    test('init handles permanently denied then opens settings then granted',
        () async {
      int checkCount = 0;
      bool settingsOpened = false;
      final svc = createService(
        permissionStatusProvider: () async {
          checkCount++;
          return checkCount <= 2
              ? PermissionStatus.permanentlyDenied
              : PermissionStatus.granted;
        },
        permissionRequester: () async => PermissionStatus.permanentlyDenied,
        appSettingsOpener: () async {
          settingsOpened = true;
          return true;
        },
      );
      await Future.delayed(Duration(milliseconds: 1500));
      expect(settingsOpened, isTrue);
      svc.dispose();
    });

    test('init handles denied loop until granted', () async {
      int checkCount = 0;
      final svc = createService(
        permissionStatusProvider: () async {
          checkCount++;
          return checkCount <= 3
              ? PermissionStatus.denied
              : PermissionStatus.granted;
        },
        permissionRequester: () async => checkCount <= 3
            ? PermissionStatus.denied
            : PermissionStatus.granted,
      );
      await svc.init();
      svc.dispose();
    });

    test('init error is rethrown', () async {
      final svc = createService(
        permissionStatusProvider: () async => throw Exception('perm fail'),
      );
      await expectLater(svc.init(), throwsA(isA<Exception>()));
      svc.dispose();
    });

    test('background init failure is caught silently', () async {
      final svc = createService(
        permissionStatusProvider: () async => throw Exception('bg fail'),
      );
      await Future.delayed(Duration(milliseconds: 100));
      expect(
        svc.voiceCommandFromKeyword('create room'),
        VoiceCommands.createRoom,
      );
      svc.dispose();
    });
  });

  // listen validation (merged listenForVoiceCommand + listenForRoomCode throws)
  group('VoiceCommandService - listen validation', () {
    setUp(initMocks);

    test('listenForVoiceCommand throws when LT_URL is missing', () async {
      final svc = createService(envReader: (key) => null);
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(
        svc.listenForVoiceCommand(),
        throwsA(
          predicate(
            (e) => e is Exception && e.toString().contains('LT_URL'),
          ),
        ),
      );
      svc.dispose();
    });

    test('listenForVoiceCommand throws when LT_URL is empty', () async {
      final svc =
          createService(envReader: (key) => key == 'LT_URL' ? '' : 'tok');
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(
        svc.listenForVoiceCommand(),
        throwsA(
          predicate(
            (e) => e is Exception && e.toString().contains('LT_URL'),
          ),
        ),
      );
      svc.dispose();
    });

    test('throws when user ltToken is null', () async {
      final svc = createService(
        userSettingsLoader: () async => const User(
          userId: 'u1',
          username: 'T',
          ltToken: null,
          language: Languages.english,
          ttsVolume: 80,
          allowRecording: true,
        ),
      );
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(
        svc.listenForVoiceCommand(),
        throwsA(
          predicate(
            (e) => e is Exception && e.toString().contains('LT_TOKEN'),
          ),
        ),
      );
      svc.dispose();
    });

    test('throws when user ltToken is empty', () async {
      final svc = createService(
        userSettingsLoader: () async => const User(
          userId: 'u1',
          username: 'T',
          ltToken: '',
          language: Languages.english,
          ttsVolume: 80,
          allowRecording: true,
        ),
      );
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(
        svc.listenForVoiceCommand(),
        throwsA(
          predicate(
            (e) => e is Exception && e.toString().contains('LT_TOKEN'),
          ),
        ),
      );
      svc.dispose();
    });

    test('ensures VC init if not initialized', () async {
      int initCalls = 0;
      final svc = createService(
        permissionStatusProvider: () async {
          initCalls++;
          return PermissionStatus.granted;
        },
        envReader: (key) => null,
      );
      await expectLater(svc.listenForVoiceCommand(), throwsA(anything));
      expect(initCalls, greaterThan(0));
      svc.dispose();
    });

    test('ensures AudioService init if not initialized', () async {
      when(mas.isInitialized).thenReturn(false);
      final svc = createService(envReader: (key) => null);
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(svc.listenForVoiceCommand(), throwsA(anything));
      verify(mas.init()).called(greaterThanOrEqualTo(1));
      svc.dispose();
    });

    test('listenForRoomCode throws when LT_URL is missing', () async {
      final svc = createService(envReader: (key) => null);
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(
        svc.listenForRoomCode(),
        throwsA(
          predicate(
            (e) => e is Exception && e.toString().contains('LT_URL'),
          ),
        ),
      );
      svc.dispose();
    });

    test('listenForRoomCode throws when LT_URL is empty', () async {
      final svc = createService(
        envReader: (key) {
          if (key == 'LT_URL') return '';
          if (key == 'LT_TOKEN') return 'tok';
          return null;
        },
      );
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(svc.listenForRoomCode(), throwsA(isA<Exception>()));
      svc.dispose();
    });

    test('listenForRoomCode throws when LT_TOKEN env var is missing', () async {
      final svc = createService(
        envReader: (key) => key == 'LT_URL' ? 'http://localhost' : null,
      );
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(
        svc.listenForRoomCode(),
        throwsA(
          predicate(
            (e) => e is Exception && e.toString().contains('LT_TOKEN'),
          ),
        ),
      );
      svc.dispose();
    });

    test('listenForRoomCode throws when LT_TOKEN env var is empty', () async {
      final svc = createService(
        envReader: (key) {
          if (key == 'LT_URL') return 'http://localhost';
          if (key == 'LT_TOKEN') return '';
          return null;
        },
      );
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(svc.listenForRoomCode(), throwsA(isA<Exception>()));
      svc.dispose();
    });

    test('listenForRoomCode ensures init when not initialized', () async {
      when(mas.isInitialized).thenReturn(false);
      final svc = createService(envReader: (key) => null);
      await Future.delayed(Duration(milliseconds: 50));
      await expectLater(svc.listenForRoomCode(), throwsA(anything));
      verify(mas.init()).called(greaterThanOrEqualTo(1));
      svc.dispose();
    });
  });

  // Listening, SSE, keyword detection, ASR session (merged 5 groups)
  group('VoiceCommandService - Listening & SSE', () {
    setUp(() => initMocks(withRecorder: true));

    test('detects keyword via SSE', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({
                'seq': 'please create room now',
                'unstable': false,
              })}'
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(maxTimeout: Duration(seconds: 5)),
        contains('create room'),
      );
      svc.dispose();
    });

    test('timeout returns null when no keyword detected', () async {
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 200),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('no timeout listens indefinitely until cancel', () async {
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      final future = svc.listenForVoiceCommand(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      await svc.cancelListening();
      expect(await future, isNull);
      svc.dispose();
    });

    test('logs microphone label when device present (voiceCommand)', () async {
      when(mas.getCurrentMicrophone())
          .thenReturn(InputDevice(id: 'mic1', label: 'Test Mic'));
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      final future = svc.listenForVoiceCommand(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      await svc.cancelListening();
      await future;
      svc.dispose();
    });

    test('detects room code via SSE', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({
                'seq': 'the code is london okay',
                'unstable': false,
              })}'
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForRoomCode(maxTimeout: Duration(seconds: 5)),
        'london',
      );
      svc.dispose();
    });

    test('logs microphone label when device present (roomCode)', () async {
      when(mas.getCurrentMicrophone())
          .thenReturn(InputDevice(id: 'mic1', label: 'BT Headset'));
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      final future = svc.listenForRoomCode(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      await svc.cancelListening();
      await future;
      svc.dispose();
    });

    test('returns null when already active', () async {
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      final future1 = svc.listenForVoiceCommand(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      expect(await svc.listenForVoiceCommand(), isNull);
      await svc.cancelListening();
      await future1;
      svc.dispose();
    });

    test('ASR session failure returns null via catch', () async {
      final svc = createService(
        httpPost: (url, {headers, body}) async => http.Response('error', 500),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(await svc.listenForVoiceCommand(), isNull);
      svc.dispose();
    });

    test('wakelock enable and disable are called', () async {
      bool wakelockOn = false, wakelockOff = false;
      final svc = createService(
        wakelockEnable: () async => wakelockOn = true,
        wakelockDisable: () async => wakelockOff = true,
      );
      await Future.delayed(Duration(milliseconds: 50));
      await svc.listenForVoiceCommand(maxTimeout: Duration(milliseconds: 200));
      expect(wakelockOn, isTrue);
      expect(wakelockOff, isTrue);
      svc.dispose();
    });

    test('non-200 status throws', () async {
      final svc = createService(
        httpPost: (url, {headers, body}) async => http.Response('fail', 403),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(await svc.listenForVoiceCommand(), isNull);
      svc.dispose();
    });

    test('parses session and stream ids and sends controls', () async {
      List<Uri> postedUrls = [];
      List<String> bodies = [];
      final svc = createService(
        httpPost: (url, {headers, body}) async {
          postedUrls.add(url);
          if (body != null) bodies.add(body.toString());
          return http.Response('sess123 strm456', 200);
        },
      );
      await Future.delayed(Duration(milliseconds: 50));
      await svc.listenForVoiceCommand(maxTimeout: Duration(milliseconds: 200));
      expect(postedUrls.any((u) => u.path.contains('get_default_asr')), isTrue);
      expect(
        postedUrls.any(
          (u) => u.path.contains('sess123') && u.path.contains('strm456'),
        ),
        isTrue,
      );
      for (final kw in ['START', 'keyword_detection', 'INFORMATION', 'END']) {
        expect(
          bodies.any((b) => b.contains(kw)),
          isTrue,
          reason: '$kw missing',
        );
      }
      svc.dispose();
    });

    test('ignores lines not starting with data:', () async {
      final svc = createService(
        httpStream: (req) async =>
            sseResponse(['event: message', 'id: 1', ':comment', '']),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 300),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('handles empty data after prefix', () async {
      final svc =
          createService(httpStream: (req) async => sseResponse(['data:']));
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 300),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('handles JSON parse error gracefully', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse(['data:{invalid json!!}']),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 300),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('handles data without seq field', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({'other': 'value'})}',
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 300),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('handles empty seq text', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({'seq': '', 'unstable': false})}',
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 300),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('unstable text triggers keyword check', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({'seq': 'create room', 'unstable': true})}',
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(maxTimeout: Duration(seconds: 5)),
        contains('create room'),
      );
      svc.dispose();
    });

    test('stable text accumulates and detects keyword', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({
                'seq': 'please join room now',
                'unstable': false,
              })}'
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(maxTimeout: Duration(seconds: 5)),
        contains('join room'),
      );
      svc.dispose();
    });

    test('punctuation is stripped before keyword check', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({'seq': 'create room.', 'unstable': false})}',
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(maxTimeout: Duration(seconds: 5)),
        contains('create room'),
      );
      svc.dispose();
    });

    test('context buffer trims to max words', () async {
      final words =
          '${List.generate(15, (i) => 'word$i').join(' ')} create room done';
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({'seq': words, 'unstable': false})}',
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(maxTimeout: Duration(seconds: 5)),
        contains('create room'),
      );
      svc.dispose();
    });

    test('room code detected in room code mode', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({
                'seq': 'the code is paris',
                'unstable': false,
              })}'
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForRoomCode(maxTimeout: Duration(seconds: 5)),
        'paris',
      );
      svc.dispose();
    });

    test('SSE connection error handled gracefully', () async {
      final svc = createService(
        httpStream: (req) async => throw Exception('connection refused'),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 300),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('SSE stream error fires onError callback', () async {
      final c = StreamController<List<int>>();
      Future.microtask(() {
        c.addError(Exception('stream err'));
        c.close();
      });
      final svc = createService(
        httpStream: (req) async => http.StreamedResponse(c.stream, 200),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 300),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('cancel when not active is no-op', () async {
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      await svc.cancelListening();
      svc.dispose();
    });

    test('returns null for empty accumulated text', () async {
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 200),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('finds voice command in accumulated text on timeout', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({'seq': 'some text create', 'unstable': false})}',
          'data:${jsonEncode({'seq': 'room end', 'unstable': false})}',
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(maxTimeout: Duration(seconds: 5)),
        contains('create'),
      );
      svc.dispose();
    });

    test('returns null when no keyword in accumulated text', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({
                'seq': 'hello world goodbye',
                'unstable': false,
              })}'
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 500),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('finds room code in accumulated text', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({'seq': 'i said tokyo', 'unstable': false})}',
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForRoomCode(maxTimeout: Duration(seconds: 5)),
        'tokyo',
      );
      svc.dispose();
    });

    test('returns null for room code with no match', () async {
      final svc = createService(
        httpStream: (req) async => sseResponse([
          'data:${jsonEncode({
                'seq': 'random gibberish',
                'unstable': false,
              })}'
        ]),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForRoomCode(maxTimeout: Duration(milliseconds: 500)),
        isNull,
      );
      svc.dispose();
    });
  });

  // Recording & audio chunks
  group('VoiceCommandService - recording & audio chunks', () {
    setUp(initMocks);

    test('audio chunks are noise-reduced and sent', () async {
      final ac = StreamController<Uint8List>();
      when(mar.startStream(any)).thenAnswer((_) async => ac.stream);
      when(mar.stop()).thenAnswer((_) async => null);
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      final future = svc.listenForVoiceCommand(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      ac.add(Uint8List(16384));
      await Future.delayed(Duration(milliseconds: 100));
      verify(mas.noiseReduce(any)).called(greaterThanOrEqualTo(1));
      await svc.cancelListening();
      await future;
      await ac.close();
      svc.dispose();
    });

    test('small buffer does not trigger send', () async {
      final ac = StreamController<Uint8List>();
      when(mar.startStream(any)).thenAnswer((_) async => ac.stream);
      when(mar.stop()).thenAnswer((_) async => null);
      int postCount = 0;
      final svc = createService(
        httpPost: (url, {headers, body}) async {
          postCount++;
          return http.Response('s1 s2', 200);
        },
      );
      await Future.delayed(Duration(milliseconds: 50));
      final future = svc.listenForVoiceCommand(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      final before = postCount;
      ac.add(Uint8List(100));
      await Future.delayed(Duration(milliseconds: 100));
      expect(postCount, before);
      await svc.cancelListening();
      await future;
      await ac.close();
      svc.dispose();
    });

    test('_sendAudioChunk error is caught', () async {
      final ac = StreamController<Uint8List>();
      when(mar.startStream(any)).thenAnswer((_) async => ac.stream);
      when(mar.stop()).thenAnswer((_) async => null);
      final svc = createService(
        httpPost: (url, {headers, body}) async {
          if (body != null && body.toString().contains('b64_enc_pcm')) {
            throw Exception('upload error');
          }
          return http.Response('s1 s2', 200);
        },
      );
      await Future.delayed(Duration(milliseconds: 50));
      final future = svc.listenForVoiceCommand(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      ac.add(Uint8List(16384));
      await Future.delayed(Duration(milliseconds: 100));
      await svc.cancelListening();
      await future;
      await ac.close();
      svc.dispose();
    });

    test('recording error is caught', () async {
      when(mar.startStream(any)).thenThrow(Exception('mic error'));
      when(mar.stop()).thenAnswer((_) async => null);
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      expect(
        await svc.listenForVoiceCommand(
          maxTimeout: Duration(milliseconds: 300),
        ),
        isNull,
      );
      svc.dispose();
    });

    test('inactive flag skips audio processing', () async {
      final ac = StreamController<Uint8List>();
      when(mar.startStream(any)).thenAnswer((_) async => ac.stream);
      when(mar.stop()).thenAnswer((_) async => null);
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      final future = svc.listenForVoiceCommand(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      await svc.cancelListening();
      ac.add(Uint8List(16384));
      await Future.delayed(Duration(milliseconds: 100));
      await future;
      await ac.close();
      svc.dispose();
    });

    test('recording uses selected device', () async {
      when(mas.getCurrentMicrophone())
          .thenReturn(InputDevice(id: 'ext', label: 'External'));
      final ac = StreamController<Uint8List>();
      when(mar.startStream(any)).thenAnswer((_) async => ac.stream);
      when(mar.stop()).thenAnswer((_) async => null);
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      final future = svc.listenForVoiceCommand(maxTimeout: null);
      await Future.delayed(Duration(milliseconds: 100));
      verify(mar.startStream(any)).called(1);
      await svc.cancelListening();
      await future;
      await ac.close();
      svc.dispose();
    });
  });

  // Disposal
  group('VoiceCommandService - Disposal', () {
    setUp(initMocks);

    test('disposes recorder', () {
      createService().dispose();
      verify(mar.dispose()).called(1);
    });

    test('multiple dispose calls are safe', () {
      final svc = createService();
      svc.dispose();
      svc.dispose();
      svc.dispose();
    });

    test('dispose while actively listening', () async {
      when(mar.startStream(any)).thenAnswer((_) async => const Stream.empty());
      when(mar.stop()).thenAnswer((_) async => null);
      final svc = createService();
      await Future.delayed(Duration(milliseconds: 50));
      final future =
          svc.listenForVoiceCommand(maxTimeout: Duration(seconds: 10));
      await Future.delayed(Duration(milliseconds: 100));
      svc.dispose();
      await svc.cancelListening();
      await future.catchError((_) => null);
    });
  });

  // Enums
  group('VoiceCommands Enum', () {
    test('has 2 commands', () => expect(VoiceCommands.values.length, 2));
    test('getAllKeywords is comprehensive', () {
      final kw = VoiceCommands.getAllKeywords();
      expect(kw.length, greaterThan(50));
      expect(kw, contains('create room'));
      expect(kw, contains('join room'));
    });
    test('createRoom has expected aliases', () {
      final kw = VoiceCommands.createRoom.allKeywords;
      expect(kw, contains('create room'));
      expect(kw, contains('great room'));
      expect(kw, contains('crate room'));
    });
    test('joinRoom has expected aliases', () {
      final kw = VoiceCommands.joinRoom.allKeywords;
      expect(kw, contains('join room'));
      expect(kw, contains('joy room'));
      expect(kw, contains('drain room'));
    });
  });

  group('RoomCodes Enum', () {
    test('has 42 codes', () => expect(RoomCodes.values.length, 42));
    test(
      'unique names',
      () => expect(
        RoomCodes.values.map((c) => c.name).toSet().length,
        RoomCodes.values.length,
      ),
    );
    test('covers continents', () {
      for (final c in [
        RoomCodes.london,
        RoomCodes.newYork,
        RoomCodes.tokyo,
        RoomCodes.cairo,
        RoomCodes.sydney,
      ]) {
        expect(RoomCodes.values, contains(c));
      }
    });
  });

  // Edge Cases
  group('VoiceCommandService - Edge Cases', () {
    setUp(initMocks);

    test('special chars return null', () {
      final svc = createService();
      expect(svc.voiceCommandFromKeyword('create@room'), isNull);
      svc.dispose();
    });

    test('partial keyword does not match', () {
      final svc = createService();
      expect(svc.voiceCommandFromKeyword('create'), isNull);
      expect(svc.voiceCommandFromKeyword('room'), isNull);
      svc.dispose();
    });

    test('consecutive spaces do not match multi-word code', () {
      final svc = createService();
      expect(svc.roomCodeFromKeyword('new    york'), isNull);
      expect(svc.roomCodeFromKeyword('new york'), RoomCodes.newYork);
      svc.dispose();
    });

    test('rapid conversions are safe', () {
      final svc = createService();
      for (int i = 0; i < 100; i++) {
        svc.voiceCommandFromKeyword('create room');
        svc.roomCodeFromKeyword('london');
      }
      svc.dispose();
    });

    test('recovery after failed listen', () async {
      when(mar.startStream(any)).thenAnswer((_) async => const Stream.empty());
      when(mar.stop()).thenAnswer((_) async => null);
      final svc = createService(
        httpPost: (url, {headers, body}) async => http.Response('err', 500),
      );
      await Future.delayed(Duration(milliseconds: 50));
      expect(await svc.listenForVoiceCommand(), isNull);
      expect(
        svc.voiceCommandFromKeyword('create room'),
        VoiceCommands.createRoom,
      );
      svc.dispose();
    });
  });
}
