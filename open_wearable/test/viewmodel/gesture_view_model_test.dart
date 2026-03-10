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

/// Fake Wearable for tests
// TODO: Replace with real FakeWearable class with required properties (name, etc.) if compilation fails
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
  });
}
