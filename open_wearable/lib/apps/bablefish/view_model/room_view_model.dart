import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data_model.dart';
import 'package:open_wearable/apps/bablefish/model/services/room_service.dart';
import 'package:open_wearable/apps/bablefish/model/user_settings_model.dart';

/// Manages the logic for creating, joining, and leaving rooms.
class RoomViewModel extends ChangeNotifier {
  final RoomService _roomService = RoomService();
  RoomData? _currentRoom;
  StreamSubscription<RoomData?>? _roomSubscription;

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  RoomData? get currentRoom => _currentRoom;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// Creates a room, stores its data in the ViewModel, and starts listening for guests.
  /// Returns true on success, false if the room already exists.
  Future<bool> createRoom(UserSettings user, String hostSessionID) async {
    _setLoading(true);

    final roomData = await _roomService.createRoom(user, hostSessionID);

    if (roomData != null) {
      _currentRoom = roomData;
      _listenToRoomChanges(roomData.roomCode);
    }

    _setLoading(false);
    return roomData != null;
  }

  /// Joins an existing room and starts listening for changes (e.g., the host leaving).
  /// Returns true on success, false if the room doesn't exist or is full.
  Future<bool> joinRoom(String roomCodeStr, UserSettings user) async {
    _setLoading(true);
    final RoomCodes roomCode;
    try {
      roomCode = RoomCodes.values.byName(roomCodeStr.toLowerCase());
    } catch (e) {
      print("Error: '$roomCodeStr' is not a valid RoomCode.");
      _setLoading(false);
      return false;
    }

    final roomData = await _roomService.joinRoom(
      user,
      roomCode,
    );

    if (roomData != null) {
      _currentRoom = roomData;
      // After joining, start listening for changes (like the host leaving).
      _listenToRoomChanges(roomData.roomCode);
    }

    _setLoading(false);
    return roomData != null;
  }

  /// Leaves the current room. Deletes it if the user is the host,
  /// or resets it to 'waiting' if the user is the guest.
  Future<void> leaveRoom(UserSettings user) async {
    if (_currentRoom == null) return;

    await _roomService.leaveRoom(_currentRoom!.roomCode, user);

    // Clean up local state
    _currentRoom = null;
    _roomSubscription?.cancel();
    _roomSubscription = null;
    notifyListeners();
  }

  /// This is the "listen method". It subscribes to real-time updates for a room.
  /// When Firebase data changes, it updates `_currentRoom` and notifies the UI.
  void _listenToRoomChanges(RoomCodes roomCode) {
    _roomSubscription?.cancel(); // Cancel any previous subscription
    _roomSubscription = _roomService.listenToRoom(roomCode).listen((roomData) {
      _currentRoom = roomData;
      // This is the magic that makes the UI react to database changes.
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    super.dispose();
  }
}
