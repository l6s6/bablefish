import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_earable_flutter/open_earable_flutter.dart';
import 'package:open_wearable/apps/bablefish/model/button_gestures.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';

import 'earable_service_test.mocks.dart';

// WearableManager is a concrete singleton with a private constructor, so we
// mock it via @GenerateMocks and control connectStream via a helper.
class _ConnectStreamHelper {
  final StreamController<Wearable> _controller =
      StreamController<Wearable>.broadcast();

  Stream<Wearable> get stream => _controller.stream;

  void add(Wearable wearable) => _controller.add(wearable);

  void close() => _controller.close();
}

@GenerateMocks([Wearable, ButtonManager, WearableManager])
void main() {
  group('EarableService', () {
    late EarableService earableService;
    late MockWearableManager mockWearableManager;
    late _ConnectStreamHelper connectHelper;
    late MockWearable mockWearable;
    late MockButtonManager mockButtonManager;
    late StreamController<ButtonEvent> buttonEventController;

    setUp(() {
      mockWearableManager = MockWearableManager();
      connectHelper = _ConnectStreamHelper();
      mockWearable = MockWearable();
      mockButtonManager = MockButtonManager();
      buttonEventController = StreamController<ButtonEvent>.broadcast();

      // Stub MockWearableManager
      when(mockWearableManager.connectStream)
          .thenAnswer((_) => connectHelper.stream);

      // Stub MockWearable
      when(mockWearable.name).thenReturn('Test Earable');
      when(mockWearable.hasCapability<ButtonManager>()).thenReturn(true);
      when(mockWearable.getCapability<ButtonManager>())
          .thenReturn(mockButtonManager);
      when(mockButtonManager.buttonEvents)
          .thenAnswer((_) => buttonEventController.stream);

      earableService = EarableService(wearableManager: mockWearableManager);
    });

    tearDown(() async {
      earableService.dispose();
      connectHelper.close();
      await buttonEventController.close();
    });

    group('Initialization', () {
      test('should create EarableService with proper initial state', () {
        expect(earableService.isConnected, false);
        expect(earableService.connectedWearable, null);
        expect(earableService.connectionStateStream, isA<Stream<Wearable?>>());
        expect(earableService.gestureStream, isA<Stream<ButtonGestures>>());
      });

      test('should initialize with custom WearableManager', () {
        final customHelper = _ConnectStreamHelper();
        final customManager = MockWearableManager();
        when(customManager.connectStream)
            .thenAnswer((_) => customHelper.stream);
        final service = EarableService(wearableManager: customManager);

        expect(service.isConnected, false);

        service.dispose();
        customHelper.close();
      });
    });

    group('Connection Management', () {
      test('should handle wearable connection through WearableManager stream',
          () async {
        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        connectHelper.add(mockWearable);
        await Future.delayed(Duration(milliseconds: 10));

        expect(earableService.isConnected, true);
        expect(earableService.connectedWearable, mockWearable);
        expect(connectionStates, contains(mockWearable));
      });

      test('should handle wearable disconnection', () async {
        // Capture the disconnect listener registered on the wearable
        VoidCallback? capturedListener;
        when(mockWearable.addDisconnectListener(any)).thenAnswer((inv) {
          capturedListener = inv.positionalArguments.first as VoidCallback;
        });

        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        connectHelper.add(mockWearable);
        await Future.delayed(Duration(milliseconds: 10));

        // Fire the disconnect
        capturedListener?.call();
        await Future.delayed(Duration(milliseconds: 10));

        expect(earableService.isConnected, false);
        expect(earableService.connectedWearable, null);
        expect(connectionStates, contains(null));
      });

      test('should connect to existing wearable successfully', () async {
        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        final result = await earableService.connectToWearable(mockWearable);

        expect(result, true);
        expect(earableService.isConnected, true);
        expect(earableService.connectedWearable, mockWearable);
        expect(connectionStates, contains(mockWearable));
      });

      test('should return true when connecting to already connected wearable',
          () async {
        await earableService.connectToWearable(mockWearable);

        final result = await earableService.connectToWearable(mockWearable);

        expect(result, true);
        expect(earableService.isConnected, true);
        expect(earableService.connectedWearable, mockWearable);
      });

      test('should replace existing wearable when connecting to different one',
          () async {
        final otherWearable = MockWearable();
        when(otherWearable.name).thenReturn('Other Earable');
        when(otherWearable.hasCapability<ButtonManager>()).thenReturn(false);
        when(otherWearable.getCapability<ButtonManager>()).thenReturn(null);

        await earableService.connectToWearable(mockWearable);

        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        final result = await earableService.connectToWearable(otherWearable);

        expect(result, true);
        expect(earableService.connectedWearable, otherWearable);
        expect(connectionStates, contains(otherWearable));
      });

      test(
          'should handle connection to wearable without ButtonManager capability',
          () async {
        final wearableNoButton = MockWearable();
        when(wearableNoButton.name).thenReturn('No Button Wearable');
        when(wearableNoButton.hasCapability<ButtonManager>()).thenReturn(false);
        when(wearableNoButton.getCapability<ButtonManager>()).thenReturn(null);

        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        final result = await earableService.connectToWearable(wearableNoButton);

        expect(result, true);
        expect(earableService.connectedWearable, wearableNoButton);
        expect(connectionStates, contains(wearableNoButton));
      });
    });

    group('Button Listener', () {
      test('should not start button listener when no wearable connected',
          () async {
        await earableService.startButtonListener();
        expect(earableService.isConnected, false);
      });

      test(
          'should not start button listener when wearable lacks ButtonManager capability',
          () async {
        final wearableNoButton = MockWearable();
        when(wearableNoButton.name).thenReturn('No Button Wearable');
        when(wearableNoButton.hasCapability<ButtonManager>()).thenReturn(false);
        when(wearableNoButton.getCapability<ButtonManager>()).thenReturn(null);

        await earableService.connectToWearable(wearableNoButton);
        await earableService.startButtonListener();

        expect(earableService.isConnected, true);
        verifyNever(mockButtonManager.buttonEvents);
      });

      test('should start button listener when wearable supports ButtonManager',
          () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        expect(earableService.isConnected, true);
        verify(mockButtonManager.buttonEvents).called(1);
      });

      test('should handle starting button listener multiple times', () async {
        await earableService.connectToWearable(mockWearable);

        await earableService.startButtonListener();
        await earableService.startButtonListener();

        expect(earableService.isConnected, true);
        // buttonEvents accessed once per startButtonListener call
        verify(mockButtonManager.buttonEvents).called(2);
      });
    });

    group('Button Gesture Detection', () {
      test('should detect single click gesture', () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        buttonEventController.add(ButtonEvent.pressed);

        // Wait for the single click timer to expire (300ms + buffer)
        await Future.delayed(Duration(milliseconds: 400));

        expect(gestures, contains(ButtonGestures.singleClick));
        expect(gestures.length, 1);
      });

      test('should detect double click gesture', () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 50));
        buttonEventController.add(ButtonEvent.pressed);

        await Future.delayed(Duration(milliseconds: 100));

        expect(gestures, contains(ButtonGestures.doubleClick));
        expect(gestures, isNot(contains(ButtonGestures.singleClick)));
        expect(gestures.length, 1);
      });

      test('should handle multiple single clicks correctly', () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 400));

        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 400));

        expect(
          gestures.where((g) => g == ButtonGestures.singleClick).length,
          2,
        );
      });

      test('should ignore button events other than pressed', () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        buttonEventController.add(ButtonEvent.released);
        await Future.delayed(Duration(milliseconds: 400));

        expect(gestures, isEmpty);
      });

      test('should reset click count after triple click', () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 50));
        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 50));
        buttonEventController.add(ButtonEvent.pressed);

        await Future.delayed(Duration(milliseconds: 400));

        expect(
          gestures.where((g) => g == ButtonGestures.doubleClick).length,
          1,
        );
        expect(
          gestures.where((g) => g == ButtonGestures.singleClick).length,
          1,
        );
      });

      test('should handle rapid button presses correctly', () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        for (int i = 0; i < 5; i++) {
          buttonEventController.add(ButtonEvent.pressed);
          await Future.delayed(Duration(milliseconds: 10));
        }

        await Future.delayed(Duration(milliseconds: 500));

        expect(gestures, isNotEmpty);
        expect(
          gestures.where((g) => g == ButtonGestures.doubleClick).length,
          greaterThan(0),
        );
      });
    });

    group('Stream Management', () {
      test('should provide connection state stream', () {
        expect(earableService.connectionStateStream, isA<Stream<Wearable?>>());
      });

      test('should provide gesture stream', () {
        expect(earableService.gestureStream, isA<Stream<ButtonGestures>>());
      });

      test('should broadcast connection state changes to multiple listeners',
          () async {
        final List<Wearable?> listener1States = [];
        final List<Wearable?> listener2States = [];

        earableService.connectionStateStream.listen(listener1States.add);
        earableService.connectionStateStream.listen(listener2States.add);

        await earableService.connectToWearable(mockWearable);

        expect(listener1States, contains(mockWearable));
        expect(listener2States, contains(mockWearable));
      });

      test('should broadcast gesture events to multiple listeners', () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> listener1Gestures = [];
        final List<ButtonGestures> listener2Gestures = [];

        earableService.gestureStream.listen(listener1Gestures.add);
        earableService.gestureStream.listen(listener2Gestures.add);

        buttonEventController.add(ButtonEvent.pressed);
        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 100));

        expect(listener1Gestures, contains(ButtonGestures.doubleClick));
        expect(listener2Gestures, contains(ButtonGestures.doubleClick));
      });
    });

    group('Resource Management', () {
      test('should dispose all resources properly', () {
        earableService.connectToWearable(mockWearable);

        expect(() => earableService.dispose(), returnsNormally);
      });

      test('should handle multiple dispose calls gracefully', () {
        earableService.dispose();
        expect(() => earableService.dispose(), returnsNormally);
      });

      test('should close streams properly on dispose', () async {
        bool connectionStreamClosed = false;
        bool gestureStreamClosed = false;

        earableService.connectionStateStream.listen(
          (_) {},
          onDone: () => connectionStreamClosed = true,
        );

        earableService.gestureStream.listen(
          (_) {},
          onDone: () => gestureStreamClosed = true,
        );

        earableService.dispose();
        await Future.delayed(Duration(milliseconds: 10));

        expect(connectionStreamClosed, true);
        expect(gestureStreamClosed, true);
      });

      test('should cancel timers on dispose', () async {
        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        buttonEventController.add(ButtonEvent.pressed);

        // Dispose before the single-click timer fires
        earableService.dispose();

        await Future.delayed(Duration(milliseconds: 400));

        expect(gestures, isEmpty);
      });
    });

    group('Edge Cases and Error Handling', () {
      test('should handle null wearable gracefully in startButtonListener',
          () async {
        expect(() => earableService.startButtonListener(), returnsNormally);
      });

      test(
          'should handle wearable connection after failed button listener start',
          () async {
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        buttonEventController.add(ButtonEvent.pressed);
        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 100));

        expect(gestures, contains(ButtonGestures.doubleClick));
      });

      test('should handle simultaneous connections gracefully', () async {
        final wearable1 = MockWearable();
        final wearable2 = MockWearable();
        when(wearable1.name).thenReturn('Wearable 1');
        when(wearable1.hasCapability<ButtonManager>()).thenReturn(false);
        when(wearable1.getCapability<ButtonManager>()).thenReturn(null);
        when(wearable2.name).thenReturn('Wearable 2');
        when(wearable2.hasCapability<ButtonManager>()).thenReturn(false);
        when(wearable2.getCapability<ButtonManager>()).thenReturn(null);

        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        final future1 = earableService.connectToWearable(wearable1);
        final future2 = earableService.connectToWearable(wearable2);

        await Future.wait([future1, future2]);

        expect(earableService.isConnected, true);
        expect(earableService.connectedWearable, wearable2);
        expect(connectionStates, isNotEmpty);
      });

      test('should handle button events without active button listener',
          () async {
        await earableService.connectToWearable(mockWearable);
        // Don't start button listener

        // Send events directly – nothing is subscribed yet
        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 100));

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);
        await Future.delayed(Duration(milliseconds: 100));

        expect(gestures, isEmpty);
      });

      test('should handle disconnection during button gesture detection',
          () async {
        VoidCallback? capturedListener;
        when(mockWearable.addDisconnectListener(any)).thenAnswer((inv) {
          capturedListener = inv.positionalArguments.first as VoidCallback;
        });

        await earableService.connectToWearable(mockWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        buttonEventController.add(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 50));

        // Simulate disconnect
        capturedListener?.call();

        await Future.delayed(Duration(milliseconds: 400));

        expect(earableService.isConnected, false);
        expect(gestures.length, lessThanOrEqualTo(1));
      });
    });
  });
}
