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
  static const Duration _kScanTimeout = Duration(seconds: 10);

  // Device identification
  static const String _kEarableDeviceNameFilter = 'earable';

  // Button state values
  static const int _kButtonStateSingleClick = 1;
  static const int _kButtonStateDoubleClick = 2;

  // Click detection
  static const int _kSingleClickCount = 1;
  static const int _kDoubleClickCount = 2;


  late final WearableManager _wearableManager;

  // Stream for button states
  Stream<int>? get buttonStateStream => _buttonStateStream?.stream;
  StreamController<int>? _buttonStateStream;

  // Sensor stream
  Stream<dynamic>? get sensorStream => _sensorStream?.stream;
  StreamController<dynamic>? _sensorStream;

  bool _isMicStreaming = false;

  // Connection management
  final StreamController<Wearable?> _connectionStateController =
    StreamController<Wearable?>.broadcast();
  Stream<Wearable?> get connectionStateStream => _connectionStateController.stream;

  Wearable? _connectedWearable;
  Wearable? get connectedWearable => _connectedWearable;

  StreamSubscription<DiscoveredDevice>? _scanSubscription;
  StreamSubscription<Wearable>? _connectSubscription;
  bool _isConnecting = false;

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

  /// Connects to devices already paired with the system.
  ///
  /// Returns a list of successfully connected wearables.
  Future<List<Wearable>> connectToSystemDevices() async {
    debugPrint('Checking for system-connected devices...');
    try {
      final wearables = await _wearableManager.connectToSystemDevices();
      debugPrint('Found ${wearables.length} system-connected devices');
      return wearables;
    } catch (e) {
      debugPrint('Error connecting to system devices: $e');
      return [];
    }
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

  /// Starts BLE scan and connects to the first found OpenEarable device.
  ///
  /// Requires Bluetooth permissions to be granted.
  /// The scan will timeout after a configured duration if no device is found.
  ///
  /// Throws an Exception if Bluetooth permissions are not granted.
  Future<void> scanAndConnect() async {
    if (_isConnecting) {
      debugPrint('Already scanning/connecting');
      return;
    }

    // Check permissions
    final hasPermissions = await _wearableManager.hasPermissions();
    if (!hasPermissions) {
      debugPrint('No Bluetooth permissions');
      throw Exception('Bluetooth permissions not granted');
    }

    debugPrint('Starting BLE scan...');
    _isConnecting = true;

    // Cancel previous subscription
    await _scanSubscription?.cancel();

    // Start scan
    await _wearableManager.startScan();

    // Listen for discovered devices
    _scanSubscription = _wearableManager.scanStream.listen((device) async {
      debugPrint('Found device: ${device.name} (${device.id})');

      // Connect to first found OpenEarable device
      if (device.name.toLowerCase().contains(_kEarableDeviceNameFilter)) {
        await connectToDevice(device);
      }
    });

    // Timeout after configured duration
    Future.delayed(_kScanTimeout, () {
      if (_isConnecting && _connectedWearable == null) {
        debugPrint('Scan timeout');
        stopScan();
      }
    });
  }

  /// Connects to a specific discovered device.
  ///
  /// Stops the ongoing scan and attempts to establish a connection
  /// to the provided device.
  Future<void> connectToDevice(DiscoveredDevice device) async {
    // Stop scan
    await stopScan();

    debugPrint('Connecting to ${device.name}...');
    try {
      final wearable = await _wearableManager.connectToDevice(device);
      debugPrint('Successfully connected to ${wearable.name}');
    } catch (e) {
      debugPrint('Connection failed: $e');
      _isConnecting = false;
      rethrow;
    }
  }


  /// Stops the ongoing BLE scan.
  Future<void> stopScan() async {
    debugPrint('Stopping scan');
    await _scanSubscription?.cancel();
    _scanSubscription = null;
    _wearableManager.setAutoConnect([]);
    _isConnecting = false;
  }

  /// Disconnects from the currently connected wearable.
  Future<void> disconnect() async {
    if (_connectedWearable == null) return;

    debugPrint('Disconnecting from ${_connectedWearable!.name}');
    await _connectedWearable!.disconnect();
    _connectedWearable = null;
    _connectionStateController.add(null);
  }



  /// Returns the button state stream.
  Stream<int> listenToButtonStates() {
    return buttonStateStream ?? const Stream.empty();
  }

  /// Returns sensor data from the sensor manager.
  Stream<dynamic> listenToSensors() {
    return sensorStream ?? const Stream.empty();
  }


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
    _buttonEventSubscription = buttonManager.buttonEvents.listen((event) {
      _handleButtonEvent(event);
    });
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


  /// Stops listening to button events.
  Future<void> stopButtonListener() async {
    await _buttonEventSubscription?.cancel();
    _buttonEventSubscription = null;
    _doubleClickTimer?.cancel();
    _clickCount = 0;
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
