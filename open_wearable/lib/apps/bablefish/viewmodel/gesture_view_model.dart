import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_earable_flutter/open_earable_flutter.dart';
import 'package:open_wearable/apps/bablefish/model/button_gestures.dart';
import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';
import 'package:open_wearable/view_models/wearables_provider.dart';

/// Callback type for voice command trigger
typedef VoiceCommandCallback = Future<void> Function();

/// Callback type for leave room action
typedef LeaveRoomCallback = Future<void> Function();

/// Callback type to check if user is currently in a room
typedef IsInRoomCallback = bool Function();

/// GestureViewModel verwaltet Earable-Gesten und deren Zähler.
///
/// Überwacht die Connection zum Earable und startet automatisch
/// das Button-Listening wenn verbunden.
///
/// Automatically connects to any already-connected wearables from the main app's
/// WearablesProvider and sets up the microphone. Works without a wearable as well.
///
/// Gesture-to-Action Mapping:
/// - Single Click (while NOT in room): Triggers voice command listening
/// - Double Click (while IN room): Leaves the current room
class GestureViewModel extends ChangeNotifier {
  static const String _kEarableNameKeyword = 'earable';

  final EarableService _earableService;
  final WearablesProvider? _wearablesProvider;

  ButtonGestures _lastGesture = ButtonGestures.none;
  DateTime? _lastGestureTime;

  // Controls whether gestures should be processed
  // Gestures are only active when inside the Bablefish mini-app
  bool _isEnabled = false;

  // Stream subscription for earable gestures
  StreamSubscription<ButtonGestures>? _gestureSubscription;

  // Callbacks for gesture actions
  VoiceCommandCallback? _onVoiceCommandTrigger;
  LeaveRoomCallback? _onLeaveRoom;
  IsInRoomCallback? _isInRoom;

  // Stream subscription for earable connection state
  StreamSubscription<dynamic>? _connectionSubscription;

  GestureViewModel({
    required EarableService earableService,
    WearablesProvider? wearablesProvider,
  })  : _earableService = earableService,
        _wearablesProvider = wearablesProvider {
    _setupGestureListener();
    _setupConnectionListener();
    // Try to connect to existing wearables from main app
    _tryConnectToExistingWearable();
  }

  //Getters for View
  EarableService get earableService => _earableService;
  ButtonGestures get lastGesture => _lastGesture;
  DateTime? get lastGestureTime => _lastGestureTime;

  /// Returns true if a wearable is currently connected
  bool get isWearableConnected => _earableService.isConnected;

  /// Returns true if gesture processing is enabled
  bool get isEnabled => _isEnabled;

  /// Enable or disable gesture processing
  ///
  /// When disabled, gestures from the wearable will be ignored.
  /// Call setEnabled(true) when entering the Bablefish mini-app.
  /// Call setEnabled(false) when leaving the Bablefish mini-app.
  void setEnabled(bool enabled) {
    if (_isEnabled != enabled) {
      _isEnabled = enabled;
      debugPrint('GestureViewModel: Gestures ${enabled ? "enabled" : "disabled"}');
      notifyListeners();
    }
  }

  /// Setup callbacks for gesture-to-action mapping.
  ///
  /// [onVoiceCommandTrigger]: Called on single click when NOT in a room
  /// [onLeaveRoom]: Called on double click when IN a room
  /// [isInRoom]: Callback to check if user is currently in a room
  void setupGestureCallbacks({
    required VoiceCommandCallback onVoiceCommandTrigger,
    required LeaveRoomCallback onLeaveRoom,
    required IsInRoomCallback isInRoom,
  }) {
    _onVoiceCommandTrigger = onVoiceCommandTrigger;
    _onLeaveRoom = onLeaveRoom;
    _isInRoom = isInRoom;
    debugPrint('GestureViewModel: Callbacks configured');
  }

  /// Attempts to connect the EarableService to any already connected wearable
  /// from the WearablesProvider. This allows Bablefish to use a wearable that
  /// was connected in the main app without requiring a separate connection step.
  ///
  /// Also automatically sets up the microphone and button listener when connected.
  Future<void> _tryConnectToExistingWearable() async {
    try {
      // Check if EarableService already has a connected wearable
      if (_earableService.isConnected) {
        debugPrint(
          'GestureViewModel: EarableService already has a connected wearable',
        );
        await _setupWearableFeatures();
        return;
      }

      // Check if WearablesProvider has any connected wearables
      if (_wearablesProvider == null) {
        debugPrint('GestureViewModel: No WearablesProvider available');
        return;
      }

      if (_wearablesProvider.wearables.isEmpty) {
        debugPrint('GestureViewModel: No wearables connected in main app');
        return;
      }

      // Find first earable from connected wearables
      final wearable = _findEarableFromWearables(_wearablesProvider.wearables);
      
      // Note: While 'wearable' is technically nullable, the .isEmpty check above 
      // guarantees we have a device. This 'if' enables Dart's type promotion 
      // and ensures 100% test coverage by removing unreachable else-paths.
      if (wearable != null) {
        debugPrint(
          'GestureViewModel: Found connected wearable: ${wearable.name}',
        );

        // Connect the EarableService to this wearable
        final success = await _earableService.connectToWearable(wearable);
        if (success) {
          debugPrint(
            'GestureViewModel: Connected EarableService to ${wearable.name}',
          );
          await _setupWearableFeatures();
        }
      }
    } catch (e) {
      // Don't fail if wearable connection fails - app should work without it
      debugPrint('GestureViewModel: Could not connect to wearable: $e');
    }
  }

  /// Finds an earable device from a list of wearables.
  /// Prefers devices with "earable" in the name but will return first device if none found.
  Wearable? _findEarableFromWearables(List<Wearable> wearables) {
    if (wearables.isEmpty) return null;

    // First try to find one with "earable" in the name
    for (final wearable in wearables) {
      if (wearable.name.toLowerCase().contains(_kEarableNameKeyword)) {
        return wearable;
      }
    }

    // Return first wearable if no earable found
    return wearables.first;
  }

  /// Sets up wearable features (button listener and microphone)
  Future<void> _setupWearableFeatures() async {
    await _earableService.startButtonListener();
    debugPrint('GestureViewModel: Button listener started');

    notifyListeners();
  }

  /// Setup listener for earable connection to auto-start button listening and microphone
  void _setupConnectionListener() {
    _connectionSubscription =
        _earableService.connectionStateStream.listen((wearable) async {
      if (wearable != null) {
        debugPrint('GestureViewModel: Earable connected, setting up features');
        await _setupWearableFeatures();
      } else {
        debugPrint('GestureViewModel: Earable disconnected');
        notifyListeners();
      }
    });
  }

  /// Setup listener for earable button gestures
  void _setupGestureListener() {
    _gestureSubscription =
        _earableService.gestureStream.listen(_handleEarableGesture);
    debugPrint('GestureViewModel: Listening to earable gestures');
  }

  /// Handles earable button gestures and triggers appropriate actions
  /// Only processes gestures when enabled (inside Bablefish mini-app)
  Future<void> _handleEarableGesture(ButtonGestures gesture) async {
    if (!_isEnabled) {
      debugPrint('GestureViewModel: Gesture ignored - gestures disabled (outside mini-app)');
      return;
    }

    debugPrint('GestureViewModel: Received gesture: $gesture');

    final inRoom = _isInRoom?.call() ?? false;
    debugPrint('GestureViewModel: Is in room: $inRoom');

    switch (gesture) {
      case ButtonGestures.singleClick:
        await _handleSingleClick(inRoom);
        break;
      case ButtonGestures.doubleClick:
        _handleDoubleClick(inRoom);
        break;
      default:
        break;
    }
  }

  /// Handles single click gesture
  /// Only triggers voice command when NOT in a room
  Future<void> _handleSingleClick(bool inRoom) async {
    if (!inRoom) {
      debugPrint('GestureViewModel: Single click - Starting voice command');
      _lastGesture = ButtonGestures.singleClick;
      _lastGestureTime = DateTime.now();
      await _onVoiceCommandTrigger?.call();
      notifyListeners();
    } else {
      debugPrint('GestureViewModel: Single click ignored - currently in room');
    }
  }

  /// Handles double click gesture
  /// Only triggers leave room when IN a room
  void _handleDoubleClick(bool inRoom) {
    if (inRoom) {
      debugPrint('GestureViewModel: Double click - Leaving room');
      _lastGesture = ButtonGestures.doubleClick;
      _lastGestureTime = DateTime.now();
      _onLeaveRoom?.call();
      notifyListeners();
    } else {
      debugPrint('GestureViewModel: Double click ignored - not in room');
    }
  }

  void onGestureDetected(ButtonGestures gesture) {
    _lastGesture = gesture;
    _lastGestureTime = DateTime.now();
    notifyListeners();
  }

  void resetGesture() {
    _lastGesture = ButtonGestures.none;
    _lastGestureTime = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _gestureSubscription?.cancel();
    _connectionSubscription?.cancel();
    debugPrint('GestureViewModel: Disposed');
    super.dispose();
  }
}
