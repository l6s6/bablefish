import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/session/room_service.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recordings/recording_view_model.dart';

class RoomViewModel extends ChangeNotifier {
  final RoomService _roomService;
  final RecordingViewModel _recordingViewModel;

  User? _currentUser;
  RoomData? _currentRoom;
  bool _isLoading = false;

  StreamSubscription<RoomData?>? _roomSubscription;

  RoomViewModel({
    required RoomService roomService,
    required RecordingViewModel recordingViewModel,
  })  : _roomService = roomService,
        _recordingViewModel = recordingViewModel;

  //Getters for View
  User? get currentUser => _currentUser;
  RoomData? get currentRoom => _currentRoom;
  bool get isLoading => _isLoading;

  Future<bool> createRoom(User user) async {
    _isLoading = true;
    notifyListeners();

    _currentUser = user;

    _currentRoom = await _roomService.createRoom(user);

    // TODO: _listenToRoomChanges(roomCode)

    _isLoading = false;

    notifyListeners();
    return _currentRoom != null;
  }

  Future<bool> joinRoom(String roomCode, User user) async {
    _isLoading = true;
    notifyListeners();

    _currentUser = user;
    try {
      RoomCodes code = RoomCodes.values.byName(roomCode);
      print('Gefunden: ${code.name}');
      _currentRoom = await _roomService.joinRoom(user, code);
    } catch (e) {
      print("Diese Stadt existiert nicht im Enum.");
    }

    // TODO: parse roomCode -> RoomCodes
    // TODO: roomService.joinRoom(user, parsedRoomCode)
    // TODO: _listenToRoomChanges(parsedRoomCode)
    // TODO: set _currentRoom

    _isLoading = false;
    notifyListeners();
    //return false;
    return _currentRoom != null;
  }

  Future<void> leaveRoom(User user) async {
    _isLoading = true;
    notifyListeners();

    await _roomService.leaveRoom(_currentRoom!.roomCode, user);

    // TODO: stop listener + cleanup

    await _roomSubscription?.cancel();
    _roomSubscription = null;

    _currentRoom = null;
    _currentUser = null;

    _isLoading = false;
    notifyListeners();
  }

  void _listenToRoomChanges(RoomCodes roomCode) {
    // TODO: _roomSubscription = _roomService.listenToRoom(roomCode).listen(...)
    // TODO: update _currentRoom and react to RoomStatus (waiting/connected)
  }

  Future<void> _startRecording() async {
    // TODO: start local audio recording (über RecordingViewModel/AudioService)
  }

  Future<void> _stopAndSaveRecording() async {
    // TODO: stop recording + create Recording + _recordingViewModel.addRecording(...)
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    super.dispose();
  }
}
