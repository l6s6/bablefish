import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data_model.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/services/audio_service.dart';
import 'package:open_wearable/apps/bablefish/model/services/room_service.dart';
import 'package:open_wearable/apps/bablefish/model/user_settings_model.dart';
import 'package:open_wearable/apps/bablefish/view_model/recording_view_model.dart';
import 'package:uuid/uuid.dart';

/// Manages the logic for creating, joining, and leaving rooms.
class RoomViewModel extends ChangeNotifier {
  final AudioService _audioService = AudioService();
  final RoomService _roomService = RoomService();
  final RecordingViewModel _recordingViewModel;
  UserSettings? _currentUser;

  RoomViewModel(this._recordingViewModel);

  RoomData? _currentRoom;
  StreamSubscription<RoomData?>? _roomSubscription;

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  RoomData? get currentRoom => _currentRoom;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<void> _stopRecording() async {
    if (_currentUser == null) return;

    final recordingPath = await _audioService.stopRecording();
    final currentRoomData = _currentRoom;
    Uuid uuid = Uuid();

    // 2. Wenn eine Aufnahme existiert und der Raum aktiv war, speichern.
    if (recordingPath != null &&
        currentRoomData != null &&
        currentRoomData.status == RoomStatus.connected) {
      print("Raum wird verlassen. Speichere Aufnahme...");

      //TODO
      final String finalTranscript = "Dies ist das finale Transkript...";
      final String currentUserId = _currentUser!.userId;
      final String partnerName = currentRoomData.hostUserId == currentUserId
          ? currentRoomData.guestUsername ?? "Partner"
          : currentRoomData.hostUsername;

      Recording recording = Recording(
        isFavourite: false,
        title: "Talk with $partnerName",
        partnerName: partnerName,
        date: DateTime.now(),
        transcript: finalTranscript,
        audioFilePath: recordingPath,
        id: uuid.v4(),
      );

      _recordingViewModel.addRecording(recording);
      print("Aufnahme erfolgreich gespeichert.");
    }
  }

  /// Creates a room, stores its data in the ViewModel, and starts listening for guests.
  /// Returns true on success, false if the room already exists.
  Future<bool> createRoom(UserSettings user, String hostSessionID) async {
    _setLoading(true);

    _currentUser = user;
    final roomData = await _roomService.createRoom(user);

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
    _currentUser = user;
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

    _audioService.startRecording();

    _setLoading(false);
    return roomData != null;
  }

  /// Leaves the current room. Deletes it if the user is the host,
  /// or resets it to 'waiting' if the user is the guest.
  Future<void> leaveRoom(UserSettings user) async {
    if (_currentRoom == null) return;

    await _stopRecording();
    await _roomService.leaveRoom(_currentRoom!.roomCode, user);

    // Clean up local state
    _currentUser = null;
    _currentRoom = null;
    _roomSubscription?.cancel();
    _roomSubscription = null;
    notifyListeners();
  }

  /// This is the "listen method". It subscribes to real-time updates for a room.
  /// When Firebase data changes, it updates `_currentRoom` and notifies the UI.
  void _listenToRoomChanges(RoomCodes roomCode) {
    _roomSubscription?.cancel(); // Cancel any previous subscription
    _roomSubscription =
        _roomService.listenToRoom(roomCode).listen((updatedRoomData) async {
      final oldStatus = _currentRoom?.status;
      final newStatus = updatedRoomData?.status;

      // Start or stop recording based on room status changes
      if (oldStatus == RoomStatus.waiting &&
          newStatus == RoomStatus.connected) {
        _audioService.startRecording();
      } else if (oldStatus == RoomStatus.connected &&
              newStatus == RoomStatus.waiting ||
          newStatus == null) {
        await _stopRecording();
      }

      _currentRoom = updatedRoomData;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    super.dispose();
  }
}
