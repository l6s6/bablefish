import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:open_earable_flutter/open_earable_flutter.dart';

import 'package:open_wearable/apps/bablefish/model/button_gestures.dart';

/// Service that encapsulates Earable-specific functionality including
/// connection management, button listening, and sensor streams.
///
/// Manages:
/// - BLE device scanning and connection
/// - Button event detection (single/double click)
/// - Sensor data streams
class EarableService {

  // Timing
  static const Duration _kDoubleClickWindow = Duration(milliseconds: 300);

  // Button state values
  static const int _kButtonStateSingleClick = 1;
  static const int _kButtonStateDoubleClick = 2;

  // Click detection
  static const int _kSingleClickCount = 1;
  static const int _kDoubleClickCount = 2;


  late final WearableManager _wearableManager;

  StreamController<int>? _buttonStateStream;
  StreamController<dynamic>? _sensorStream;

  // Connection management
  final StreamController<Wearable?> _connectionStateController =
    StreamController<Wearable?>.broadcast();
  Stream<Wearable?> get connectionStateStream => _connectionStateController.stream;

  Wearable? _connectedWearable;
  Wearable? get connectedWearable => _connectedWearable;

  StreamSubscription<DiscoveredDevice>? _scanSubscription;
  StreamSubscription<Wearable>? _connectSubscription;

  // Button event management
  StreamSubscription<ButtonEvent>? _buttonEventSubscription;
  final StreamController<ButtonGestures> _gestureController =
  StreamController<ButtonGestures>.broadcast();

  Stream<ButtonGestures> get gestureStream => _gestureController.stream;

  // Double-click detection
  Timer? _doubleClickTimer;
  int _clickCount = 0;


  EarableService({WearableManager? wearableManager}) {
    _wearableManager = wearableManager ?? WearableManager();
    _setupConnectionListener();
    _buttonStateStream = StreamController<int>.broadcast();
    _sensorStream = StreamController<dynamic>.broadcast();
  }


  /// Sets up the connection listener for wearable devices.
  ///
  /// Listens to connection events and updates the connection state.
  /// Also sets up disconnect listeners for connected devices.
  void _setupConnectionListener() {
    _connectSubscription = _wearableManager.connectStream.listen((wearable) {
      debugPrint('Wearable connected: ${wearable.name}');
      _connectedWearable = wearable;
      _connectionStateController.add(wearable);

      // Setup disconnect listener
      wearable.addDisconnectListener(() {
        debugPrint('Wearable disconnected: ${wearable.name}');
        _connectedWearable = null;
        _connectionStateController.add(null);
      });
    });
  }

  /// Connects the EarableService to an already-connected Wearable object.
  ///
  /// This is useful when the wearable was connected through the main app's
  /// WearablesProvider and we want to use it in Bablefish.
  ///
  /// Returns true if connection was successful, false otherwise.
  Future<bool> connectToWearable(Wearable wearable) async {
    if (_connectedWearable == wearable) {
      debugPrint('EarableService: Already connected to ${wearable.name}');
      return true;
    }

    debugPrint('EarableService: Connecting to ${wearable.name}...');
    _connectedWearable = wearable;
    _connectionStateController.add(wearable);

    // Setup disconnect listener
    wearable.addDisconnectListener(() {
      debugPrint('EarableService: Wearable disconnected: ${wearable.name}');
      _connectedWearable = null;
      _connectionStateController.add(null);
    });

    debugPrint('EarableService: Connected to ${wearable.name}');
    return true;
  }

  /// Checks if there is currently a connected wearable
  bool get isConnected => _connectedWearable != null;

  /// Starts listening to button events from the connected wearable.
  ///
  /// Detects single and double click gestures based on button press timing.
  /// Does nothing if no wearable is connected or if the wearable doesn't
  /// support button functionality.
  Future<void> startButtonListener() async {
    if (_connectedWearable == null) {
      debugPrint('No Earable connected');
      return;
    }

    // Check ButtonManager capability
    if (!_connectedWearable!.hasCapability<ButtonManager>()) {
      debugPrint('Wearable does not support ButtonManager');
      return;
    }

    final buttonManager = _connectedWearable!.getCapability<ButtonManager>()!;
    debugPrint(
      'Starting button listener for ${_connectedWearable!.name}...',
    );

    await _buttonEventSubscription?.cancel();
    _buttonEventSubscription = buttonManager.buttonEvents.listen(_handleButtonEvent);
  }

  /// Handles button events and delegates to press handler.
  void _handleButtonEvent(ButtonEvent event) {
    debugPrint('Button event: $event');

    if (event == ButtonEvent.pressed) {
      _handleButtonPress();
    }
  }

  /// Handles button press events and detects single/double clicks.
  ///
  /// Uses a timer window to distinguish between single and double clicks.
  /// Single click fires after the window expires with one press.
  /// Double click fires immediately when two presses occur within the window.
  void _handleButtonPress() {
    _clickCount++;

    _doubleClickTimer?.cancel();

    if (_clickCount == _kSingleClickCount) {
      _doubleClickTimer = Timer(_kDoubleClickWindow, () {
        debugPrint('Single Click');
        _gestureController.add(ButtonGestures.singleClick);
        _buttonStateStream?.add(_kButtonStateSingleClick);
        _clickCount = 0;
      });
    } else if (_clickCount == _kDoubleClickCount) {
      _doubleClickTimer?.cancel();
      debugPrint('Double Click');
      _gestureController.add(ButtonGestures.doubleClick);
      _buttonStateStream?.add(_kButtonStateDoubleClick);
      _clickCount = 0;
    }
  }

  /// Cleans up all resources and closes streams.
  void dispose() {
    _scanSubscription?.cancel();
    _connectSubscription?.cancel();
    _buttonEventSubscription?.cancel();
    _doubleClickTimer?.cancel();
    _gestureController.close();
    _connectionStateController.close();
    _buttonStateStream?.close();
    _sensorStream?.close();
    debugPrint('EarableService disposed');
  }
}
