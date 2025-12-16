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
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class RoomViewModel extends ChangeNotifier {
  final RoomService _roomService = RoomService();
  final LectureTranslatorService _ltService = LectureTranslatorService();
  final AudioService _audioService = AudioService(); // Der getrennte Service
  final RecordingViewModel _recordingViewModel;

  UserSettings? _currentUser;
  bool _areStreamsActive = false;
  RoomData? _currentRoom;
  String? _currentRecordingPath;
  StreamSubscription<RoomData?>? _roomSubscription;

  String _ownLatestTranscript = "";
  String _partnerLatestTranscript = "";
  final List<String> _fullConversationTranscript = [];

  String get ownLatestTranscript => _ownLatestTranscript;
  String get partnerLatestTranscript => _partnerLatestTranscript;
  bool get isLoading => _isLoading;
  bool _isLoading = false;
  RoomData? get currentRoom => _currentRoom;

  RoomViewModel(this._recordingViewModel) {
    _ltService.ownTranscriptStream.listen(_handleOwnTranscript);
    _ltService.partnerTranscriptStream.listen(_handlePartnerTranscript);
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _handleOwnTranscript(String transcript) {
    _ownLatestTranscript = transcript;
    _fullConversationTranscript.add('Me: $transcript');
    notifyListeners();
  }

  void _handlePartnerTranscript(String transcript) {
    _partnerLatestTranscript = transcript;
    _fullConversationTranscript.add('Partner: $transcript');
    notifyListeners();
  }

  Future<bool> createRoom(UserSettings user) async {
    _setLoading(true);
    final ltIds = await _ltService.startOwnSession();
    if (ltIds == null) {
      _setLoading(false);
      return false;
    }
    _currentUser = user;
    final roomData = await _roomService.createRoom(user, ltIds.sessionId);
    if (roomData != null) {
      _currentRoom = roomData;
      _listenToRoomChanges(roomData.roomCode);
      _setLoading(false);
      return true;
    } else {
      await _ltService.stopOwnSession();
      _setLoading(false);
      return false;
    }
  }

  Future<bool> joinRoom(String roomCodeStr, UserSettings user) async {
    _setLoading(true);
    _currentUser = user;
    final RoomCodes roomCode;
    try {
      roomCode = RoomCodes.values.byName(roomCodeStr.toLowerCase());
    } catch (e) {
      _setLoading(false);
      return false;
    }
    final ltIds = await _ltService.startOwnSession();
    if (ltIds == null) {
      _setLoading(false);
      return false;
    }
    final roomData =
        await _roomService.joinRoom(user, ltIds.sessionId, roomCode);
    if (roomData != null) {
      _currentRoom = roomData;
      _listenToRoomChanges(roomData.roomCode);
      await _startAllStreamsAndRecordings(); // Gast startet sofort
      _setLoading(false);
      return true;
    } else {
      await _ltService.stopOwnSession();
      _setLoading(false);
      return false;
    }
  }

  Future<void> leaveRoom(UserSettings user) async {
    if (_currentRoom == null) return;
    _roomSubscription?.cancel();
    _roomSubscription = null;
    if (_areStreamsActive) {
      await _stopAllStreamsAndRecordings();
    }
    await _roomService.leaveRoom(_currentRoom!.roomCode, user);
    _cleanUpState();
    notifyListeners();
  }

  void _listenToRoomChanges(RoomCodes roomCode) {
    _roomSubscription?.cancel();
    _roomSubscription =
        _roomService.listenToRoom(roomCode).listen((updatedRoomData) async {
      final oldStatus = _currentRoom?.status;
      final newStatus = updatedRoomData?.status;
      final previousRoom = _currentRoom;

      if (oldStatus == RoomStatus.waiting &&
          newStatus == RoomStatus.connected &&
          _currentUser?.userId == updatedRoomData?.hostUserId) {
        _currentRoom = updatedRoomData;
        await _startAllStreamsAndRecordings(); // Host startet, wenn Gast beitritt
        notifyListeners();
      } else if (oldStatus == RoomStatus.connected &&
          (newStatus == RoomStatus.waiting || newStatus == null)) {
        if (_areStreamsActive) {
          _currentRoom = previousRoom;
          await _stopAllStreamsAndRecordings();
        }
        _currentRoom = updatedRoomData;
        if (newStatus == null) {
          _cleanUpState();
        }
        notifyListeners();
      } else {
        _currentRoom = updatedRoomData;
        notifyListeners();
      }
    });
  }

  Future<void> _startAllStreamsAndRecordings() async {
    if (_areStreamsActive) return;
    print("--- STARTING ALL STREAMS AND RECORDING ---");
    final directory = await getApplicationDocumentsDirectory();
    _currentRecordingPath =
        '${directory.path}/bablefish_${DateTime.now().millisecondsSinceEpoch}.m4a';

    // Getrennte Aufrufe an die beiden Services
    await _ltService.startAudioStreaming();
    await _audioService.startRecording(_currentRecordingPath!);

    final partnerSessionId = _currentRoom!.hostUserId == _currentUser!.userId
        ? _currentRoom!.guestSessionId
        : _currentRoom!.hostSessionId;
    if (partnerSessionId != null) {
      _ltService.listenToPartnerSession(partnerSessionId);
    }
    _areStreamsActive = true;
  }

  Future<void> _stopAllStreamsAndRecordings() async {
    if (!_areStreamsActive) return;
    print("--- STOPPING ALL STREAMS AND RECORDING ---");

    // Getrennte Aufrufe an die beiden Services
    await _ltService.stopOwnSession();
    await _audioService.stopRecording();
    _ltService.stopListeningToPartner();

    if (_currentRecordingPath != null && _currentUser != null) {
      Uuid uuid = Uuid();
      final String finalTranscript = _fullConversationTranscript.join('\n');
      final String partnerName =
          _currentRoom!.hostUserId == _currentUser!.userId
              ? _currentRoom!.guestUsername ?? "Partner"
              : _currentRoom!.hostUsername;

      Recording recording = Recording(
        isFavourite: false,
        title: "Talk with $partnerName",
        partnerName: partnerName,
        date: DateTime.now(),
        transcript: finalTranscript,
        audioFilePath: _currentRecordingPath!,
        id: uuid.v4(),
      );
      _recordingViewModel.addRecording(recording);
      print("Recording metadata saved successfully.");
    }

    _fullConversationTranscript.clear();
    _currentRecordingPath = null;
    _areStreamsActive = false;
  }

  void _cleanUpState() {
    _currentUser = null;
    _currentRoom = null;
    _roomSubscription?.cancel();
    _roomSubscription = null;
    _areStreamsActive = false;
    _ownLatestTranscript = "";
    _partnerLatestTranscript = "";
    _fullConversationTranscript.clear();
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    _ltService.dispose();
    _audioService.dispose(); // Wichtig: Den neuen Service ebenfalls aufräumen
    super.dispose();
  }
}
