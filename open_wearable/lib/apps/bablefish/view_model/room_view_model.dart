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

  // Exposes the translation stream from the LT service to the UI.
  Stream<String> get translationStream =>
      _ltService?.translationStream ?? Stream.empty();

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<void> _stopRecording() async {
    if (_currentUser == null) return;

    final recordingPath = await _audioService.stopRecording();
    final currentRoomData = _currentRoom;
    Uuid uuid = Uuid();

    // Wenn eine Aufnahme existiert und der Raum aktiv war, speichern.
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

  /// 1. Starts a Lecture Translator session.
  /// 2. If successful, creates a corresponding room in Firebase.
  Future<bool> createRoom(UserSettings user) async {
    _setLoading(true);

    _currentUser = user;

    // Each user starts their own LT session.
    _ltService = LectureTranslatorService();
    final ltIds = await _ltService!.startSession();
    if (ltIds == null) {
      print("Failed to start LT session. Aborting room creation.");
      _setLoading(false);
      return false;
    }

    // Try to find an available Firebase room.
    final roomData = await _roomService.createRoom(
      user,
      ltIds.sessionId, // Use the new session ID.
    );

    if (roomData != null) {
      _currentRoom = roomData;
      _listenToRoomChanges(roomData.roomCode);
      _setLoading(false);
      return true;
    } else {
      print("Failed to create Firebase room (no available rooms or error).");
      await _ltService?.stopSession();
      _ltService = null;
      _setLoading(false);
      return false;
    }
  }

  /// 1. Starts a Lecture Translator session.
  /// 2. If successful, joins the corresponding Firebase room.
  Future<bool> joinRoom(String roomCodeStr, UserSettings user) async {
    _setLoading(true);

    _currentUser = user;
    RoomCodes roomCode;
    try {
      roomCode = RoomCodes.values.byName(roomCodeStr.toLowerCase());
    } catch (e) {
      print("Error: '$roomCodeStr' is not a valid RoomCode.");
      _setLoading(false);
      return false;
    }

    // Each user starts their own LT session.
    _ltService = LectureTranslatorService();
    final ltIds = await _ltService!.startSession();
    if (ltIds == null) {
      print("Failed to start LT session. Aborting room joining.");
      _setLoading(false);
      return false;
    }

    final roomData = await _roomService.joinRoom(
      user,
      ltIds.sessionId, // Use the new session ID for the guest.
      roomCode,
    );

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

  /// Starts the audio streaming to the Lecture Translator.
  /// This should be called from the UI when the conversation view is ready.
  void _startStreaming() {
    _ltService?.startAudioStreaming();
  }

  /// Stops the audio streaming.
  void _stopStreaming() {
    _ltService?.stopAudioStreaming();
  }

  Future<void> leaveRoom(UserSettings user) async {
    if (_currentRoom == null) return;

    await _stopRecording();

    await _roomService.leaveRoom(_currentRoom!.roomCode, user);
    await _ltService?.stopSession(); // Also stop the LT session.

    // Clean up local state.
    _currentRoom = null;
    _roomSubscription?.cancel();
    _roomSubscription = null;
    _ltService = null; // Dispose of the service instance.
    notifyListeners();
  }

  void _listenToRoomChanges(RoomCodes roomCode) {
    _roomSubscription?.cancel(); // Cancel any previous subscription
    _roomSubscription =
        _roomService.listenToRoom(roomCode).listen((updatedRoomData) async {
      final oldStatus = _currentRoom?.status;
      final newStatus = updatedRoomData?.status;

      // Start or stop recording based on room status changes
      if (oldStatus == RoomStatus.waiting &&
          newStatus == RoomStatus.connected) {
        _startStreaming();
        _audioService.startRecording();
      } else if (oldStatus == RoomStatus.connected &&
              newStatus == RoomStatus.waiting ||
          newStatus == null) {
        _stopStreaming();
        await _stopRecording();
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
