import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data_model.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/services/audio_service.dart';
import 'package:open_wearable/apps/bablefish/model/services/lecture_translator_service.dart';
import 'package:open_wearable/apps/bablefish/model/services/room_service.dart';
import 'package:open_wearable/apps/bablefish/model/user_settings_model.dart';
import 'package:open_wearable/apps/bablefish/view_model/recording_view_model.dart';
import 'package:uuid/uuid.dart';

/// Manages the logic and state for room creation, joining, and in-conversation events.
class RoomViewModel extends ChangeNotifier {
  final AudioService _audioService = AudioService();
  final RoomService _roomService = RoomService();
  final RecordingViewModel _recordingViewModel;
  UserSettings? _currentUser;

  RoomViewModel(this._recordingViewModel);
  // The LT service is nullable because it only exists while in a room.
  LectureTranslatorService? _ltService;

  RoomData? _currentRoom;
  StreamSubscription<RoomData?>? _roomSubscription;

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  RoomData? get currentRoom => _currentRoom;

  // Exposes both translation streams from the LT service to the UI.
  Stream<String> get ownTranslationStream =>
      _ltService?.ownTranslationStream ?? Stream.empty();
  Stream<String> get partnerTranslationStream =>
      _ltService?.partnerTranslationStream ?? Stream.empty();

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<void> _stopRecording() async {
    if (_currentUser == null) return;

    final recordingPath = await _audioService.stopRecording();
    final currentRoomData = _currentRoom;
    Uuid uuid = Uuid();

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

  Future<bool> createRoom(UserSettings user) async {
    _setLoading(true);
    _currentUser = user;
    _ltService = LectureTranslatorService();
    final ltIds = await _ltService!.startSession();
    if (ltIds == null) {
      _setLoading(false);
      return false;
    }
    final roomData = await _roomService.createRoom(user, ltIds.sessionId);
    if (roomData != null) {
      _currentRoom = roomData;
      _listenToRoomChanges(roomData.roomCode);
      _setLoading(false);
      return true;
    } else {
      await _ltService?.stopSession();
      _ltService = null;
      _setLoading(false);
      return false;
    }
  }

  Future<bool> joinRoom(String roomCodeStr, UserSettings user) async {
    _setLoading(true);
    _currentUser = user;
    RoomCodes roomCode;
    try {
      roomCode = RoomCodes.values.byName(roomCodeStr.toLowerCase());
    } catch (e) {
      _setLoading(false);
      return false;
    }
    _ltService = LectureTranslatorService();
    final ltIds = await _ltService!.startSession();
    if (ltIds == null) {
      _setLoading(false);
      return false;
    }
    final roomData =
        await _roomService.joinRoom(user, ltIds.sessionId, roomCode);
    if (roomData != null) {
      _currentRoom = roomData;
      _listenToRoomChanges(roomCode);
    } else {
      await _ltService?.stopSession();
      _ltService = null;
    }
    _setLoading(false);
    return roomData != null;
  }

  void _startStreaming() {
    _ltService?.startAudioStreaming();
  }

  void _stopStreaming() {
    _ltService?.stopAudioStreaming();
  }

  Future<void> leaveRoom(UserSettings user) async {
    if (_currentRoom == null) return;
    await _stopRecording();
    await _roomService.leaveRoom(_currentRoom!.roomCode, user);
    await _ltService?.stopSession();
    _currentRoom = null;
    _roomSubscription?.cancel();
    _roomSubscription = null;
    _ltService = null;
    notifyListeners();
  }

  void _listenToRoomChanges(RoomCodes roomCode) {
    _roomSubscription?.cancel();
    _roomSubscription =
        _roomService.listenToRoom(roomCode).listen((updatedRoomData) async {
      if (_currentUser == null) return;

      final oldStatus = _currentRoom?.status;
      final newStatus = updatedRoomData?.status;
      final isHost = updatedRoomData?.hostUserId == _currentUser!.userId;

      if (oldStatus == RoomStatus.waiting &&
          newStatus == RoomStatus.connected) {
        print("Partner has joined.");
        // You are the host, listen to the guest's stream.
        if (isHost) {
          _ltService?.listenToPartnerStream(updatedRoomData!.guestSessionId!);
        } else {
          // You are the guest, listen to the host's stream.
          _ltService?.listenToPartnerStream(updatedRoomData!.hostSessionId);
        }
        _startStreaming();
        _audioService.startRecording();
      } else if (oldStatus == RoomStatus.connected &&
          (newStatus == RoomStatus.waiting || newStatus == null)) {
        print("Partner has left or room was closed.");
        _stopStreaming();
        await _stopRecording();
        // If you are now the host, you need to restart listening for a new partner.
        if (updatedRoomData != null &&
            updatedRoomData.hostUserId == _currentUser!.userId) {
          _ltService?.listenToPartnerStream(
              updatedRoomData.guestSessionId ?? ""); // Reset partner stream
        } else if (newStatus == null) {
          // Room was deleted, clean up completely.
          leaveRoom(_currentUser!);
        }
      }

      _currentRoom = updatedRoomData;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    _ltService?.dispose();
    super.dispose();
  }
}
