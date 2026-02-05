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
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Manages the logic for creating, joining, and leaving rooms.
class RoomViewModel extends ChangeNotifier {
  final AudioService _audioService = AudioService();
  final RoomService _roomService = RoomService();
  final RecordingViewModel _recordingViewModel;
  UserSettings? _currentUser;

  bool _isRecordingActive = false;
  String? _currentRecordingPath;
  DateTime? _startTime;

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

  Future<void> _startRecording() async {
    if (_isRecordingActive) return; // Verhindere doppeltes Starten

    final directory = await getApplicationDocumentsDirectory();
    _currentRecordingPath =
        '${directory.path}/bablefish_${DateTime.now().millisecondsSinceEpoch}.m4a';
    _startTime = DateTime.now();

    await _audioService.startRecording(_currentRecordingPath!);
    _isRecordingActive = true;
    print("Recording STARTED for this device.");
  }

  Future<void> _stopAndSaveRecording() async {
    if (!_isRecordingActive || _currentUser == null || _currentRoom == null) {
      return;
    }
    print("Stopping and saving recording...");
    await _audioService.stopRecording();
    _isRecordingActive = false;

    final recordingPath = _currentRecordingPath;
    if (recordingPath == null) return;

    final Uuid uuid = Uuid();
    final String currentUserId = _currentUser!.userId;
    final String partnerName = _currentRoom!.hostUserId == currentUserId
        ? _currentRoom!.guestUsername ?? "Partner"
        : _currentRoom!.hostUsername;

    final Recording recording = Recording(
      id: uuid.v4(),
      title: "Talk with $partnerName",
      partnerName: partnerName,
      startTime: _startTime!,
      endTime: DateTime.now(),
      isFavourite: false,
      transcript: "TODO: Transcript integration",
      audioFilePath: recordingPath,
    );

    _recordingViewModel.addRecording(recording);
    print("Recording saved successfully: $partnerName at $recordingPath");

    // Zustand für die nächste Aufnahme zurücksetzen
    _startTime = null;
    _currentRecordingPath = null;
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
      // TODO: Connect to LT
      await _startRecording();
    }

    _setLoading(false);
    return roomData != null;
  }

  /// Leaves the current room. Deletes it if the user is the host,
  /// or resets it to 'waiting' if the user is the guest.
  Future<void> leaveRoom(UserSettings user) async {
    if (_currentRoom == null) return;

    _roomSubscription?.cancel();
    _roomSubscription = null;

    await _stopAndSaveRecording();
    await _roomService.leaveRoom(_currentRoom!.roomCode, user);

    _cleanUpState();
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
      final previousRoom = _currentRoom;
      final isHost = _currentUser?.userId == updatedRoomData?.hostUserId;

      _currentRoom = updatedRoomData;

      // Case 1: I'm the host and the guest joins
      if (oldStatus == RoomStatus.waiting &&
          newStatus == RoomStatus.connected &&
          isHost) {
        print(
          "As HOST, detected that partner has joined. Starting my streams...",
        );
        // TODO: COnnect to LT
        await _startRecording();
        _startTime = DateTime.now();
      }
      // Case 2: My partner leaves the room
      else if (oldStatus == RoomStatus.connected &&
          (newStatus == RoomStatus.waiting || newStatus == null)) {
        print(
          "Listener detected that the other user has left. Stopping my streams...",
        );
        _currentRoom = previousRoom;
        await _stopAndSaveRecording();
        _currentRoom = updatedRoomData;
      }

      notifyListeners();
    });
  }

  /// Cleans up the state after leaving the room.
  void _cleanUpState() {
    _currentUser = null;
    _currentRoom = null;
    _roomSubscription?.cancel();
    _roomSubscription = null;
    _isRecordingActive = false;
    _currentRecordingPath = null;
    _startTime = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    super.dispose();
  }
}
