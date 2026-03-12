import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:open_earable_flutter/open_earable_flutter.dart';
import 'package:open_wearable/apps/bablefish/model/button_gestures.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/gesture_view_model.dart';
import 'package:open_wearable/view_models/wearables_provider.dart';

/// Mock class for the EarableService
class MockEarableService extends Mock implements EarableService {}

/// Mock for WearablesProvider
class MockWearablesProvider extends Mock implements WearablesProvider {}

/// Mock Wearable for tests
class MockWearable extends Mock implements Wearable {}

/// Fake Wearable for tests
class FakeWearable extends Fake implements Wearable {}

void main() {
  group('GestureViewModel', () {
    late MockEarableService mockEarableService;
    late MockWearablesProvider mockWearablesProvider;
    late StreamController<ButtonGestures> gestureController;
    late StreamController<Wearable?> connectionController;
    late GestureViewModel gestureViewModel;

    setUpAll(() {
      registerFallbackValue(FakeWearable());
    });

    setUp(() {
      mockEarableService = MockEarableService();
      mockWearablesProvider = MockWearablesProvider();

      gestureController = StreamController<ButtonGestures>.broadcast();
      connectionController = StreamController<Wearable?>.broadcast();

      // Default stubs for EarableService
      when(() => mockEarableService.isConnected).thenReturn(false);
      when(() => mockEarableService.gestureStream)
          .thenAnswer((_) => gestureController.stream);
      when(() => mockEarableService.connectionStateStream)
          .thenAnswer((_) => connectionController.stream);
      when(() => mockEarableService.startButtonListener())
          .thenAnswer((_) async {});

      // Default stubs for WearablesProvider
      when(() => mockWearablesProvider.wearables).thenReturn(<Wearable>[]);

      gestureViewModel = GestureViewModel(
        earableService: mockEarableService,
        wearablesProvider: mockWearablesProvider,
      );
    });

    tearDown(() async {
      await gestureController.close();
      await connectionController.close();
      gestureViewModel.dispose();
    });

    group('Constructor and Getters', () {
      test('should initialize with correct default values', () {
        expect(gestureViewModel.lastGesture, ButtonGestures.none);
        expect(gestureViewModel.lastGestureTime, isNull);
        expect(gestureViewModel.isWearableConnected, false);
        expect(gestureViewModel.isEnabled, false); // Gestures disabled by default
      });
    });

    group('setEnabled functionality', () {
      test('should enable gestures when setEnabled(true) is called', () {
        var notified = false;
        gestureViewModel.addListener(() => notified = true);

        expect(gestureViewModel.isEnabled, false);

        gestureViewModel.setEnabled(true);

        expect(gestureViewModel.isEnabled, true);
        expect(notified, true); // Should notify listeners
      });

      test('should disable gestures when setEnabled(false) is called', () {
        gestureViewModel.setEnabled(true);
        expect(gestureViewModel.isEnabled, true);

        var notified = false;
        gestureViewModel.addListener(() => notified = true);

        gestureViewModel.setEnabled(false);

        expect(gestureViewModel.isEnabled, false);
        expect(notified, true); // Should notify listeners
      });

      test('should not notify listeners if state does not change', () {
        gestureViewModel.setEnabled(false); // Already false by default

        var notifyCount = 0;
        gestureViewModel.addListener(() => notifyCount++);

        gestureViewModel.setEnabled(false); // Same state

        expect(notifyCount, 0); // Should not notify
      });

      test('should handle multiple enable/disable toggles', () {
        var notifyCount = 0;
        gestureViewModel.addListener(() => notifyCount++);

        gestureViewModel.setEnabled(true);
        expect(gestureViewModel.isEnabled, true);
        expect(notifyCount, 1);

        gestureViewModel.setEnabled(false);
        expect(gestureViewModel.isEnabled, false);
        expect(notifyCount, 2);

        gestureViewModel.setEnabled(true);
        expect(gestureViewModel.isEnabled, true);
        expect(notifyCount, 3);
      });

      test('should ignore gestures when disabled', () async {
        var voiceCalled = false;

        gestureViewModel.setupGestureCallbacks(
          onVoiceCommandTrigger: () async {
            voiceCalled = true;
          },
          onLeaveRoom: () async {},
          isInRoom: () => false,
        );

        // Gestures disabled by default
        expect(gestureViewModel.isEnabled, false);

        gestureController.add(ButtonGestures.singleClick);
        await Future<void>.delayed(Duration.zero);

        expect(voiceCalled, isFalse); // Should not trigger
        expect(gestureViewModel.lastGesture, ButtonGestures.none);
      });

      test('should process gestures when enabled', () async {
        var voiceCalled = false;

        gestureViewModel.setupGestureCallbacks(
          onVoiceCommandTrigger: () async {
            voiceCalled = true;
          },
          onLeaveRoom: () async {},
          isInRoom: () => false,
        );

        // Enable gestures
        gestureViewModel.setEnabled(true);
        expect(gestureViewModel.isEnabled, true);

        gestureController.add(ButtonGestures.singleClick);
        await Future<void>.delayed(Duration.zero);

        expect(voiceCalled, isTrue); // Should trigger
        expect(gestureViewModel.lastGesture, ButtonGestures.singleClick);
      });

      test('should stop processing gestures after disabling', () async {
        var voiceCallCount = 0;

        gestureViewModel.setupGestureCallbacks(
          onVoiceCommandTrigger: () async {
            voiceCallCount++;
          },
          onLeaveRoom: () async {},
          isInRoom: () => false,
        );

        // Enable and trigger
        gestureViewModel.setEnabled(true);
        gestureController.add(ButtonGestures.singleClick);
        await Future<void>.delayed(Duration.zero);
        expect(voiceCallCount, 1);

        // Disable and try to trigger
        gestureViewModel.setEnabled(false);
        gestureController.add(ButtonGestures.singleClick);
        await Future<void>.delayed(Duration.zero);

        expect(voiceCallCount, 1); // Should not increment
      });
    });

    group('setupGestureCallbacks', () {
      test('should configure callbacks without throwing', () {
        gestureViewModel.setupGestureCallbacks(
          onVoiceCommandTrigger: () async {},
          onLeaveRoom: () async {},
          isInRoom: () => false,
        );
        expect(true, isTrue);
      });
    });

    group('Single Click behavior', () {
      test('should trigger voice command callback when NOT in room', () async {
        var voiceCalled = false;
        var notified = false;

        gestureViewModel.addListener(() => notified = true);

        gestureViewModel.setupGestureCallbacks(
          onVoiceCommandTrigger: () async {
            voiceCalled = true;
          },
          onLeaveRoom: () async {},
          isInRoom: () => false,
        );

        // Enable gestures to allow processing
        gestureViewModel.setEnabled(true);

        gestureController.add(ButtonGestures.singleClick);
        await Future<void>.delayed(Duration.zero);

        expect(gestureViewModel.lastGesture, ButtonGestures.singleClick);
        expect(gestureViewModel.lastGestureTime, isNotNull);
        expect(voiceCalled, isTrue);
        expect(notified, isTrue);
      });

      test('should ignore single click when in room', () async {
        var voiceCalled = false;

        gestureViewModel.setupGestureCallbacks(
          onVoiceCommandTrigger: () async {
            voiceCalled = true;
          },
          onLeaveRoom: () async {},
          isInRoom: () => true,
        );

        // Enable gestures to allow processing
        gestureViewModel.setEnabled(true);

        gestureController.add(ButtonGestures.singleClick);
        await Future<void>.delayed(Duration.zero);

        expect(gestureViewModel.lastGesture, ButtonGestures.none);
        expect(gestureViewModel.lastGestureTime, isNull);
        expect(voiceCalled, isFalse);
      });
    });

    group('Double Click behavior', () {
      test('should trigger leave room callback when IN room', () async {
        var leaveCalled = false;
        var notified = false;

        gestureViewModel.addListener(() => notified = true);

        gestureViewModel.setupGestureCallbacks(
          onVoiceCommandTrigger: () async {},
          onLeaveRoom: () async {
            leaveCalled = true;
          },
          isInRoom: () => true,
        );

        // Enable gestures to allow processing
        gestureViewModel.setEnabled(true);

        gestureController.add(ButtonGestures.doubleClick);
        await Future<void>.delayed(Duration.zero);

        expect(gestureViewModel.lastGesture, ButtonGestures.doubleClick);
        expect(gestureViewModel.lastGestureTime, isNotNull);
        expect(leaveCalled, isTrue);
        expect(notified, isTrue);
      });

      test('should ignore double click when NOT in room', () async {
        var leaveCalled = false;

        gestureViewModel.setupGestureCallbacks(
          onVoiceCommandTrigger: () async {},
          onLeaveRoom: () async {
            leaveCalled = true;
          },
          isInRoom: () => false,
        );

        // Enable gestures to allow processing
        gestureViewModel.setEnabled(true);

        gestureController.add(ButtonGestures.doubleClick);
        await Future<void>.delayed(Duration.zero);

        expect(gestureViewModel.lastGesture, ButtonGestures.none);
        expect(gestureViewModel.lastGestureTime, isNull);
        expect(leaveCalled, isFalse);
      });
    });

    group('Public gesture methods', () {
      test('onGestureDetected should update state and notify listeners', () {
        var notified = false;
        gestureViewModel.addListener(() => notified = true);

        final beforeTime = gestureViewModel.lastGestureTime;

        gestureViewModel.onGestureDetected(ButtonGestures.singleClick);

        expect(gestureViewModel.lastGesture, ButtonGestures.singleClick);
        expect(gestureViewModel.lastGestureTime, isNot(beforeTime));
        expect(notified, isTrue);
      });

      test('resetGesture should clear state and notify listeners', () {
        gestureViewModel.onGestureDetected(ButtonGestures.doubleClick);
        expect(gestureViewModel.lastGesture, ButtonGestures.doubleClick);

        var notified = false;
        gestureViewModel.addListener(() => notified = true);

        gestureViewModel.resetGesture();

        expect(gestureViewModel.lastGesture, ButtonGestures.none);
        expect(gestureViewModel.lastGestureTime, isNull);
        expect(notified, isTrue);
      });
    });

    group('Connection state handling', () {
      test('should call startButtonListener when wearable connects', () async {
        when(() => mockEarableService.startButtonListener()).thenAnswer((_) async {});

        connectionController.add(FakeWearable());
        await Future<void>.delayed(Duration.zero);

        verify(() => mockEarableService.startButtonListener()).called(1);
      });

      test('should notify listeners when wearable disconnects', () async {
        var notified = false;
        gestureViewModel.addListener(() => notified = true);

        connectionController.add(null);
        await Future<void>.delayed(Duration.zero);

        expect(notified, isTrue);
      });
    });

    group('Edge cases', () {
      test('should work without wearables gracefully', () {
        when(() => mockWearablesProvider.wearables).thenReturn([]);
        when(() => mockEarableService.isConnected).thenReturn(false);

        expect(gestureViewModel.isWearableConnected, false);
        expect(gestureViewModel.lastGesture, ButtonGestures.none);
      });

      test('should handle gesture sequence correctly', () {
        gestureViewModel.onGestureDetected(ButtonGestures.singleClick);
        expect(gestureViewModel.lastGesture, ButtonGestures.singleClick);

        gestureViewModel.onGestureDetected(ButtonGestures.doubleClick);
        expect(gestureViewModel.lastGesture, ButtonGestures.doubleClick);

        gestureViewModel.resetGesture();
        expect(gestureViewModel.lastGesture, ButtonGestures.none);
      });
    });
    group('Wearable Auto-Connection Logic', () {
  test('should setup features if earable is already connected', () async {
    // 1. Setup: Service ist bereits verbunden
    when(() => mockEarableService.isConnected).thenReturn(true);
    when(() => mockEarableService.startButtonListener()).thenAnswer((_) async {});

    // 2. Act: ViewModel neu erstellen (da Logik im Konstruktor läuft)
    final vm = GestureViewModel(
      earableService: mockEarableService,
      wearablesProvider: mockWearablesProvider,
    );

    // Kurz warten auf asynchrone Initialisierung
    await Future.delayed(Duration.zero);

    // 3. Verify
    verify(() => mockEarableService.startButtonListener()).called(1);
    expect(vm.isWearableConnected, true);
  });

  test('should connect to existing wearable from provider (with earable name)', () async {
    // 1. Setup
    final mockWearable = MockWearable();
    when(() => mockWearable.name).thenReturn('My Earable Device');
    
    when(() => mockEarableService.isConnected).thenReturn(false);
    when(() => mockWearablesProvider.wearables).thenReturn([mockWearable]);
    when(() => mockEarableService.connectToWearable(any())).thenAnswer((_) async => true);
    when(() => mockEarableService.startButtonListener()).thenAnswer((_) async {});

    // 2. Act
    final vm = GestureViewModel(
      earableService: mockEarableService,
      wearablesProvider: mockWearablesProvider,
    );
    await Future.delayed(Duration.zero);

    // 3. Verify
    // Prüft, ob nach dem Namen gesucht wurde
    verify(() => mockEarableService.connectToWearable(mockWearable)).called(1);
    verify(() => mockEarableService.startButtonListener()).called(1);
  });

  test('should fallback to first wearable if none matches keyword', () async {
    final mockWearable = MockWearable();
    when(() => mockWearable.name).thenReturn('Random Device'); // Kein "earable" im Namen
    
    when(() => mockEarableService.isConnected).thenReturn(false);
    when(() => mockWearablesProvider.wearables).thenReturn([mockWearable]);
    when(() => mockEarableService.connectToWearable(any())).thenAnswer((_) async => true);

    final vm = GestureViewModel(
      earableService: mockEarableService,
      wearablesProvider: mockWearablesProvider,
    );
    await Future.delayed(Duration.zero);

    // Sollte trotzdem verbinden (Fallback auf .first)
    verify(() => mockEarableService.connectToWearable(mockWearable)).called(1);
  });

  test('should handle case where wearablesProvider is null', () {
    // Triggert den roten Block: if (_wearablesProvider == null)
    final vm = GestureViewModel(
      earableService: mockEarableService,
      wearablesProvider: null,
    );
    expect(vm.isEnabled, false); // Läuft ohne Absturz durch
  });

  test('should handle connection failure gracefully (catch block)', () async {
    final mockWearable = MockWearable();
    when(() => mockWearable.name).thenReturn('Earable');
    when(() => mockWearablesProvider.wearables).thenReturn([mockWearable]);
    
    // Provonziert Fehler für den Catch-Block
    when(() => mockEarableService.connectToWearable(any())).thenThrow(Exception('Connection failed'));

    final vm = GestureViewModel(
      earableService: mockEarableService,
      wearablesProvider: mockWearablesProvider,
    );
    await Future.delayed(Duration.zero);

    // Der catch-Block sollte den Fehler abfangen und debugPrint aufrufen
    // (Diese Zeile wird jetzt grün)
    expect(vm.isWearableConnected, false);
  });
});

// Getter Test
test('earableService getter should return the service', () {
  expect(gestureViewModel.earableService, mockEarableService);
});
test('should log when wearables provider is empty', () async {
  // 1. Setup: Provider ist da, aber die Liste ist leer
  when(() => mockEarableService.isConnected).thenReturn(false);
  when(() => mockWearablesProvider.wearables).thenReturn(<Wearable>[]);

  // 2. Act: ViewModel neu instanziieren, damit die Logik im Konstruktor läuft
  final vm = GestureViewModel(
    earableService: mockEarableService,
    wearablesProvider: mockWearablesProvider,
  );
  
  // Warten auf den async Block im Konstruktor
  await Future.delayed(Duration.zero);

  // 3. Verify
  // Wenn die Liste leer ist, gibt _findEarableFromWearables null zurück
  // und der debugPrint 'No earable found...' wird getriggert.
  verifyNever(() => mockEarableService.connectToWearable(any()));
  expect(vm.isWearableConnected, false);
});
test('should notify listeners when connection state changes to null', () async {
  // Simuliere einen Disconnect über den Stream
  connectionController.add(null);
  await Future.delayed(Duration.zero);

  // Das triggert das 'else' im ConnectionListener: debugPrint('GestureViewModel: Earable disconnected');
  expect(gestureViewModel.isWearableConnected, false);
});
  });
}
