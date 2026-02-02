import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:open_earable_flutter/open_earable_flutter.dart';

enum EarableButtonGesture {
  singleClick,
  doubleClick,
}

/// EarableService kapselt die Earable-spezifischen Funktionen
/// inklusive Connection Management, Button Listening und Sensor-Streams.
class EarableService {

  late final WearableManager _wearableManager;

  // Stream für Button States
  Stream<int>? get buttonStateStream => _buttonStateStream?.stream;
  StreamController<int>? _buttonStateStream;

  // Sensor Stream (placeholder für Sensoren)
  Stream<dynamic>? get sensorStream => _sensorStream?.stream;
  StreamController<dynamic>? _sensorStream;

  bool _isMicStreaming = false;

  // ============= EXTENDED ATTRIBUTES (Connection Management) =============
  final StreamController<Wearable?> _connectionStateController =
  StreamController<Wearable?>.broadcast();
  Stream<Wearable?> get connectionStateStream => _connectionStateController.stream;

  Wearable? _connectedWearable;
  Wearable? get connectedWearable => _connectedWearable;

  StreamSubscription<DiscoveredDevice>? _scanSubscription;
  StreamSubscription<Wearable>? _connectSubscription;
  bool _isConnecting = false;

  // Button Event Management
  StreamSubscription<ButtonEvent>? _buttonEventSubscription;
  final StreamController<EarableButtonGesture> _gestureController =
  StreamController<EarableButtonGesture>.broadcast();
  Stream<EarableButtonGesture> get gestureStream => _gestureController.stream;

  // Doppelklick-Erkennung
  Timer? _doubleClickTimer;
  int _clickCount = 0;
  static const Duration _doubleClickWindow = Duration(milliseconds: 300);

  // ============= CONSTRUCTOR =============
  EarableService({WearableManager? wearableManager}) {
    _wearableManager = wearableManager ?? WearableManager();
    _setupConnectionListener();
    _buttonStateStream = StreamController<int>.broadcast();
    _sensorStream = StreamController<dynamic>.broadcast();
  }

  // ============= CONNECTION MANAGEMENT =============

  /// Setup Connection Listener
  void _setupConnectionListener() {
    _connectSubscription = _wearableManager.connectStream.listen((wearable) {
      debugPrint('✅ Wearable connected: ${wearable.name}');
      _connectedWearable = wearable;
      _connectionStateController.add(wearable);

      // Setup disconnect listener
      wearable.addDisconnectListener(() {
        debugPrint('❌ Wearable disconnected: ${wearable.name}');
        _connectedWearable = null;
        _connectionStateController.add(null);
      });
    });
  }

  /// Verbindet zu bereits vom System verbundenen Geräten
  Future<List<Wearable>> connectToSystemDevices() async {
    debugPrint('🔍 Checking for system-connected devices...');
    try {
      final wearables = await _wearableManager.connectToSystemDevices();
      debugPrint('✅ Found ${wearables.length} system-connected devices');
      return wearables;
    } catch (e) {
      debugPrint('❌ Error connecting to system devices: $e');
      return [];
    }
  }

  /// Connects the EarableService to an already-connected Wearable object.
  /// This is useful when the wearable was connected through the main app's
  /// WearablesProvider and we want to use it in Bablefish.
  ///
  /// Returns true if connection was successful, false otherwise.
  Future<bool> connectToWearable(Wearable wearable) async {
    if (_connectedWearable == wearable) {
      debugPrint('ℹ️ EarableService: Already connected to ${wearable.name}');
      return true;
    }

    debugPrint('🔗 EarableService: Connecting to ${wearable.name}...');
    _connectedWearable = wearable;
    _connectionStateController.add(wearable);

    // Setup disconnect listener
    wearable.addDisconnectListener(() {
      debugPrint('❌ EarableService: Wearable disconnected: ${wearable.name}');
      _connectedWearable = null;
      _connectionStateController.add(null);
    });

    debugPrint('✅ EarableService: Connected to ${wearable.name}');
    return true;
  }

  /// Checks if there is currently a connected wearable
  bool get isConnected => _connectedWearable != null;

  /// Startet BLE Scan und verbindet zu erstem gefundenen OpenEarable
  Future<void> scanAndConnect() async {
    if (_isConnecting) {
      debugPrint('Already scanning/connecting');
      return;
    }

    // Prüfe Permissions
    final hasPermissions = await _wearableManager.hasPermissions();
    if (!hasPermissions) {
      debugPrint('No Bluetooth permissions');
      throw Exception('Bluetooth permissions not granted');
    }

    debugPrint('Starting BLE scan...');
    _isConnecting = true;

    // Cleanup alte Subscription
    await _scanSubscription?.cancel();

    // Starte Scan
    await _wearableManager.startScan();

    // Höre auf gefundene Geräte
    _scanSubscription = _wearableManager.scanStream.listen((device) async {
      debugPrint('Found device: ${device.name} (${device.id})');

      // Verbinde zum ersten gefundenen OpenEarable
      if (device.name.toLowerCase().contains('earable')) {
        await connectToDevice(device);
      }
    });

    // Timeout nach 10 Sekunden
    Future.delayed(const Duration(seconds: 10), () {
      if (_isConnecting && _connectedWearable == null) {
        debugPrint('Scan timeout');
        stopScan();
      }
    });
  }

  /// Verbinde zu spezifischem Device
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

  /// Stoppt BLE Scan
  Future<void> stopScan() async {
    debugPrint('Stopping scan');
    await _scanSubscription?.cancel();
    _scanSubscription = null;
    _wearableManager.setAutoConnect([]);
    _isConnecting = false;
  }

  /// Trennt aktuelle Verbindung
  Future<void> disconnect() async {
    if (_connectedWearable == null) return;

    debugPrint('Disconnecting from ${_connectedWearable!.name}');
    await _connectedWearable!.disconnect();
    _connectedWearable = null;
    _connectionStateController.add(null);
  }



  /// Liefert den Button-State-Stream
  Stream<int> listenToButtonStates() {
    return buttonStateStream ?? const Stream.empty();
  }

  /// Liefert Sensor-Daten aus dem sensorManager
  Stream<dynamic> listenToSensors() {
    return sensorStream ?? const Stream.empty();
  }

  /// Startet den Mikrofon-Stream des Earable
  Future<void> startMicStream() async {
    if (_connectedWearable == null) {
      throw Exception('No Earable connected');
    }

    _isMicStreaming = true;
    debugPrint('Mic streaming started');
    // Implementierung abhängig von OpenEarable API
  }

  /// Stoppt den Mikrofon-Stream
  Future<void> stopMicStream() async {
    _isMicStreaming = false;
    debugPrint('Mic streaming stopped');
  }

  /// Liefert Audio-Daten vom Earable-Mikrofon
  Stream<Uint8List> listenToMic() {
    // Implementierung abhängig von OpenEarable API
    // Placeholder für jetzt
    return const Stream.empty();
  }

  // ============= BUTTON LISTENING =============

  /// Startet Button-Listening
  Future<void> startButtonListener() async {
    if (_connectedWearable == null) {
      debugPrint('⚠️ No Earable connected');
      return;
    }

    // Prüfe ButtonManager Capability
    if (!_connectedWearable!.hasCapability<ButtonManager>()) {
      debugPrint('⚠️ Wearable does not support ButtonManager');
      return;
    }

    final buttonManager = _connectedWearable!.getCapability<ButtonManager>()!;
    debugPrint('👂 Starting button listener for ${_connectedWearable!.name}...');

    await _buttonEventSubscription?.cancel();
    _buttonEventSubscription = buttonManager.buttonEvents.listen((event) {
      _handleButtonEvent(event);
    });
  }

  void _handleButtonEvent(ButtonEvent event) {
    debugPrint('🔘 Button event: $event');

    if (event == ButtonEvent.pressed) {
      _handleButtonPress();
    }
  }

  void _handleButtonPress() {
    _clickCount++;

    _doubleClickTimer?.cancel();

    if (_clickCount == 1) {
      _doubleClickTimer = Timer(_doubleClickWindow, () {
        debugPrint('👆 Single Click');
        _gestureController.add(EarableButtonGesture.singleClick);
        _buttonStateStream?.add(1);
        _clickCount = 0;
      });
    } else if (_clickCount == 2) {
      _doubleClickTimer?.cancel();
      debugPrint('👆👆 Double Click');
      _gestureController.add(EarableButtonGesture.doubleClick);
      _buttonStateStream?.add(2);
      _clickCount = 0;
    }
  }

  /// Stoppt Button-Listening
  Future<void> stopButtonListener() async {
    await _buttonEventSubscription?.cancel();
    _buttonEventSubscription = null;
    _doubleClickTimer?.cancel();
    _clickCount = 0;
  }

  // ============= DISPOSE =============

  void dispose() {
    _scanSubscription?.cancel();
    _connectSubscription?.cancel();
    _buttonEventSubscription?.cancel();
    _doubleClickTimer?.cancel();
    _gestureController.close();
    _connectionStateController.close();
    _buttonStateStream?.close();
    _sensorStream?.close();
    debugPrint('🗑️ EarableService disposed');
  }
}
