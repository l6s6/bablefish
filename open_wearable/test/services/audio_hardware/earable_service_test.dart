import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_earable_flutter/open_earable_flutter.dart';
import 'package:open_wearable/apps/bablefish/model/button_gestures.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';

/// Test implementations for creating fake wearable objects without external mocking libraries
class _TestWearableManager implements WearableManager {
  final StreamController<Wearable> _connectController =
      StreamController<Wearable>.broadcast();

  @override
  Stream<Wearable> get connectStream => _connectController.stream;

  void simulateConnection(Wearable wearable) {
    _connectController.add(wearable);
  }

  @override
  void dispose() {
    _connectController.close();
  }

  // Implement other WearableManager methods as no-op for testing
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestWearable implements Wearable {
  final String _name;
  final bool _hasButtonManager;
  final _TestButtonManager? _buttonManager;
  final List<VoidCallback> _disconnectListeners = [];

  _TestWearable(this._name, {bool hasButtonManager = true})
      : _hasButtonManager = hasButtonManager,
        _buttonManager = hasButtonManager ? _TestButtonManager() : null;

  @override
  String get name => _name;

  @override
  bool hasCapability<T>() {
    if (T == ButtonManager) {
      return _hasButtonManager;
    }
    return false;
  }

  @override
  T? getCapability<T>() {
    if (T == ButtonManager && _buttonManager != null) {
      return _buttonManager as T;
    }
    return null;
  }

  @override
  void addDisconnectListener(VoidCallback listener) {
    _disconnectListeners.add(listener);
  }

  void simulateDisconnect() {
    for (final listener in _disconnectListeners) {
      listener();
    }
  }

  // Implement other Wearable methods as no-op for testing
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestButtonManager implements ButtonManager {
  final StreamController<ButtonEvent> _buttonEventController =
      StreamController<ButtonEvent>.broadcast();

  @override
  Stream<ButtonEvent> get buttonEvents => _buttonEventController.stream;

  void simulateButtonEvent(ButtonEvent event) {
    _buttonEventController.add(event);
  }

  void dispose() {
    _buttonEventController.close();
  }

  // Implement other ButtonManager methods as no-op for testing
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Unit tests for the [EarableService] class.
///
/// These tests verify the correct behavior of:
/// - Connection management with wearable devices
/// - Button event detection and gesture recognition
/// - Single and double click gesture handling
/// - Stream management for connection state and gestures
/// - Resource cleanup and disposal
/// - Error handling for various scenarios
void main() {
  group('EarableService', () {
    late EarableService earableService;
    late _TestWearableManager testWearableManager;
    late _TestWearable testWearable;
    late _TestButtonManager testButtonManager;

    setUp(() {
      testWearableManager = _TestWearableManager();
      testWearable = _TestWearable('Test Earable');
      testButtonManager =
          testWearable.getCapability<ButtonManager>() as _TestButtonManager;
      earableService = EarableService(wearableManager: testWearableManager);
    });

    tearDown(() {
      earableService.dispose();
      testWearableManager.dispose();
      testButtonManager.dispose();
    });

    group('Initialization', () {
      test('should create EarableService with proper initial state', () {
        expect(earableService.isConnected, false);
        expect(earableService.connectedWearable, null);
        expect(earableService.connectionStateStream, isA<Stream<Wearable?>>());
        expect(earableService.gestureStream, isA<Stream<ButtonGestures>>());
      });

      test('should initialize with custom WearableManager', () {
        final customManager = _TestWearableManager();
        final service = EarableService(wearableManager: customManager);

        expect(service.isConnected, false);

        service.dispose();
        customManager.dispose();
      });
    });

    group('Connection Management', () {
      test('should handle wearable connection through WearableManager stream',
          () async {
        // Arrange
        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        // Act
        testWearableManager.simulateConnection(testWearable);
        await Future.delayed(
            Duration(milliseconds: 10)); // Allow stream to process

        // Assert
        expect(earableService.isConnected, true);
        expect(earableService.connectedWearable, testWearable);
        expect(connectionStates, contains(testWearable));
      });

      test('should handle wearable disconnection', () async {
        // Arrange
        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        // Connect the wearable first
        testWearableManager.simulateConnection(testWearable);
        await Future.delayed(Duration(milliseconds: 10));

        // Act - trigger disconnect
        testWearable.simulateDisconnect();
        await Future.delayed(Duration(milliseconds: 10));

        // Assert
        expect(earableService.isConnected, false);
        expect(earableService.connectedWearable, null);
        expect(connectionStates, contains(null));
      });

      test('should connect to existing wearable successfully', () async {
        // Arrange
        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        // Act
        final result = await earableService.connectToWearable(testWearable);

        // Assert
        expect(result, true);
        expect(earableService.isConnected, true);
        expect(earableService.connectedWearable, testWearable);
        expect(connectionStates, contains(testWearable));
      });

      test('should return true when connecting to already connected wearable',
          () async {
        // Arrange
        await earableService.connectToWearable(testWearable);

        // Act
        final result = await earableService.connectToWearable(testWearable);

        // Assert
        expect(result, true);
        expect(earableService.isConnected, true);
        expect(earableService.connectedWearable, testWearable);
      });

      test('should replace existing wearable when connecting to different one',
          () async {
        // Arrange
        final otherWearable = _TestWearable('Other Earable');
        await earableService.connectToWearable(testWearable);

        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        // Act
        final result = await earableService.connectToWearable(otherWearable);

        // Assert
        expect(result, true);
        expect(earableService.connectedWearable, otherWearable);
        expect(connectionStates, contains(otherWearable));
      });

      test(
          'should handle connection to wearable without ButtonManager capability',
          () async {
        // Arrange
        final wearableNoButton =
            _TestWearable('No Button Wearable', hasButtonManager: false);
        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        // Act
        final result = await earableService.connectToWearable(wearableNoButton);

        // Assert
        expect(result, true);
        expect(earableService.connectedWearable, wearableNoButton);
        expect(connectionStates, contains(wearableNoButton));
      });
    });

    group('Button Listener', () {
      test('should not start button listener when no wearable connected',
          () async {
        // Act & Assert - should not throw
        await earableService.startButtonListener();
        expect(earableService.isConnected, false);
      });

      test(
          'should not start button listener when wearable lacks ButtonManager capability',
          () async {
        // Arrange
        final wearableNoButton =
            _TestWearable('No Button Wearable', hasButtonManager: false);
        await earableService.connectToWearable(wearableNoButton);

        // Act - should complete without error
        await earableService.startButtonListener();

        // Assert - no exceptions thrown
        expect(earableService.isConnected, true);
      });

      test('should start button listener when wearable supports ButtonManager',
          () async {
        // Arrange
        await earableService.connectToWearable(testWearable);

        // Act
        await earableService.startButtonListener();

        // Assert - should complete without error
        expect(earableService.isConnected, true);
      });

      test('should handle starting button listener multiple times', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);

        // Act - start multiple times
        await earableService.startButtonListener();
        await earableService.startButtonListener();

        // Assert - should not throw
        expect(earableService.isConnected, true);
      });
    });

    group('Button Gesture Detection', () {
      test('should detect single click gesture', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Act
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);

        // Wait for the single click timer to expire (300ms + buffer)
        await Future.delayed(Duration(milliseconds: 400));

        // Assert
        expect(gestures, contains(ButtonGestures.singleClick));
        expect(gestures.length, 1);
      });

      test('should detect double click gesture', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Act - Send two button presses within the double click window
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 50));
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);

        // Wait a bit for processing
        await Future.delayed(Duration(milliseconds: 100));

        // Assert
        expect(gestures, contains(ButtonGestures.doubleClick));
        expect(gestures, isNot(contains(ButtonGestures.singleClick)));
        expect(gestures.length, 1);
      });

      test('should handle multiple single clicks correctly', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Act - Send single click, wait, then another single click
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 400));

        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 400));

        // Assert
        expect(
            gestures.where((g) => g == ButtonGestures.singleClick).length, 2);
      });

      test('should ignore button events other than pressed', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Act - Send non-pressed button events
        testButtonManager.simulateButtonEvent(ButtonEvent.released);
        await Future.delayed(Duration(milliseconds: 400));

        // Assert
        expect(gestures, isEmpty);
      });

      test('should reset click count after triple click', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Act - Send three quick button presses
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 50));
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 50));
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);

        // Wait for any timers to complete
        await Future.delayed(Duration(milliseconds: 400));

        // Assert - Should get one double click and one single click after reset
        expect(
            gestures.where((g) => g == ButtonGestures.doubleClick).length, 1);
        expect(
            gestures.where((g) => g == ButtonGestures.singleClick).length, 1);
      });

      test('should handle rapid button presses correctly', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Act - Send many rapid button presses (more than 2)
        for (int i = 0; i < 5; i++) {
          testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
          await Future.delayed(Duration(milliseconds: 10));
        }

        // Wait for processing
        await Future.delayed(Duration(milliseconds: 500));

        // Assert - Should handle gracefully without crashing
        expect(gestures, isNotEmpty);
        // Should detect at least one double click from rapid presses
        expect(gestures.where((g) => g == ButtonGestures.doubleClick).length,
            greaterThan(0));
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
        // Arrange
        final List<Wearable?> listener1States = [];
        final List<Wearable?> listener2States = [];

        earableService.connectionStateStream.listen(listener1States.add);
        earableService.connectionStateStream.listen(listener2States.add);

        // Act
        await earableService.connectToWearable(testWearable);

        // Assert
        expect(listener1States, contains(testWearable));
        expect(listener2States, contains(testWearable));
      });

      test('should broadcast gesture events to multiple listeners', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> listener1Gestures = [];
        final List<ButtonGestures> listener2Gestures = [];

        earableService.gestureStream.listen(listener1Gestures.add);
        earableService.gestureStream.listen(listener2Gestures.add);

        // Act
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 100));

        // Assert
        expect(listener1Gestures, contains(ButtonGestures.doubleClick));
        expect(listener2Gestures, contains(ButtonGestures.doubleClick));
      });
    });

    group('Resource Management', () {
      test('should dispose all resources properly', () {
        // Arrange - Create some subscriptions
        earableService.connectToWearable(testWearable);

        // Act & Assert - Should not throw
        expect(() => earableService.dispose(), returnsNormally);
      });

      test('should handle multiple dispose calls gracefully', () {
        // Act & Assert
        earableService.dispose();
        expect(() => earableService.dispose(), returnsNormally);
      });

      test('should close streams properly on dispose', () async {
        // Arrange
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

        // Act
        earableService.dispose();
        await Future.delayed(Duration(milliseconds: 10));

        // Assert
        expect(connectionStreamClosed, true);
        expect(gestureStreamClosed, true);
      });

      test('should cancel timers on dispose', () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Start a single click timer
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);

        // Act - dispose before timer expires
        earableService.dispose();

        // Wait longer than single click window
        await Future.delayed(Duration(milliseconds: 400));

        // Assert - No single click should be detected after dispose
        expect(gestures, isEmpty);
      });
    });

    group('Edge Cases and Error Handling', () {
      test('should handle null wearable gracefully in startButtonListener',
          () async {
        // Act & Assert
        expect(() => earableService.startButtonListener(), returnsNormally);
      });

      test(
          'should handle wearable connection after failed button listener start',
          () async {
        // Arrange - Try to start button listener without wearable
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Act - Connect wearable and start button listener
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        // Send button event
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 100));

        // Assert
        expect(gestures, contains(ButtonGestures.doubleClick));
      });

      test('should handle simultaneous connections gracefully', () async {
        // Arrange
        final wearable1 = _TestWearable('Wearable 1');
        final wearable2 = _TestWearable('Wearable 2');

        final List<Wearable?> connectionStates = [];
        earableService.connectionStateStream.listen(connectionStates.add);

        // Act - connect to multiple wearables quickly
        final future1 = earableService.connectToWearable(wearable1);
        final future2 = earableService.connectToWearable(wearable2);

        await Future.wait([future1, future2]);

        // Assert - should have the last connected wearable
        expect(earableService.isConnected, true);
        expect(earableService.connectedWearable, wearable2);
        // Check that at least one wearable connection was recorded
        expect(connectionStates, isNotEmpty);
      });

      test('should handle button events without active button listener',
          () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        // Don't start button listener

        // Act - send button events directly to button manager
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 100));

        // Assert - should not crash, no gestures should be detected
        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);
        await Future.delayed(Duration(milliseconds: 100));
        expect(gestures, isEmpty);
      });

      test('should handle disconnection during button gesture detection',
          () async {
        // Arrange
        await earableService.connectToWearable(testWearable);
        await earableService.startButtonListener();

        final List<ButtonGestures> gestures = [];
        earableService.gestureStream.listen(gestures.add);

        // Act - start single click, then disconnect before timer expires
        testButtonManager.simulateButtonEvent(ButtonEvent.pressed);
        await Future.delayed(Duration(milliseconds: 50));

        testWearable.simulateDisconnect();

        await Future.delayed(Duration(milliseconds: 400));

        // Assert - should handle gracefully
        expect(earableService.isConnected, false);
        // May or may not have detected single click depending on timing
        expect(gestures.length, lessThanOrEqualTo(1));
      });
    });
  });
}
