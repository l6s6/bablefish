import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/session/room_service.dart';
import 'package:open_wearable/apps/bablefish/services/translator_service/translator_service.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';
import 'package:permission_handler/permission_handler.dart';

import '../model/recording.dart';
/// ViewModel for managing room state and providing data for the UI.
///
/// It exposes the current room/user, basic loading/session flags, and a read-only transcript,
/// and notifies listeners when these values change.
class RoomViewModel extends ChangeNotifier {
  final RoomService _roomService;
  final RecordingViewModel _recordingViewModel;
  final TranslatorService _translatorService;

  User? _currentUser;
  RoomData? _currentRoom;
  bool _isLoading = false;
  bool _isTranslationActive = false;
  String? _mySessionId;

  DateTime? _startTime;
  String? _cachedPartnerName; // Cache partner name for recording
  bool _isRecordingSaved = false; // Guard to prevent duplicate saves

  StreamSubscription<RoomData?>? _roomSubscription;

  // Transcript für die UI
  final List<String> _conversationTranscript = [];

  RoomViewModel({
    required RoomService roomService,
    required RecordingViewModel recordingViewModel,
    TranslatorService? translatorService,
  })  : _roomService = roomService,
        _recordingViewModel = recordingViewModel,
        _translatorService = translatorService ?? TranslatorService() {
    // Setup TranslatorService callbacks
    _setupTranslatorCallbacks();
  }

  //Getters for View
  User? get currentUser => _currentUser;
  RoomData? get currentRoom => _currentRoom;
  bool get isLoading => _isLoading;
  bool get isTranslationActive => _isTranslationActive;
  TranslatorStatus get translationStatus => _translatorService.status;
  List<String> get transcript => List.unmodifiable(_conversationTranscript);
  TranslatorService get translatorService => _translatorService;
  bool get isPartnerSpeaking => _translatorService.isPartnerSpeaking;

  /// Returns true if the user is currently in a room
  bool get isInRoom => _currentRoom != null;

  /// Setup callbacks für den TranslatorService
  void _setupTranslatorCallbacks() {
    // Callback für Text-Updates vom LT
    _translatorService.onTranscriptUpdated = (text) {
      _conversationTranscript.add(text);
      notifyListeners();
    };

    // Callback für Status-Updates
    _translatorService.onStatusChanged = (status) {
      notifyListeners();
    };

    // Callback für Partner-Speaking-Updates
    _translatorService.onPartnerSpeakingChanged = (isSpeaking) {
      notifyListeners();
    };
  }

  Future<bool> createRoom(User user) async {
    _isLoading = true;
    notifyListeners();

    _currentUser = user;

    _currentRoom = await _roomService.createRoom(user);
    _listenToRoomChanges(_currentRoom!.roomCode);

    _isLoading = false;

    notifyListeners();
    return _currentRoom != null;
  }

  Future<bool> joinRoom(String roomCode, User user) async {
    _isLoading = true;
    notifyListeners();

    _currentUser = user;
    try {
      RoomCodes code = RoomCodes.values.firstWhere(
        (code) => code.name.toLowerCase() == roomCode.toLowerCase(),
      );
      _listenToRoomChanges(code);
      _currentRoom = await _roomService.joinRoom(user, code);
    } catch (e) {
      print("This City does not exists in Enum.");
    }

    _isLoading = false;
    notifyListeners();

    return _currentRoom != null;
  }

  Future<void> leaveRoom(User user) async {
    if (!isInRoom) return;

    _isLoading = true;
    notifyListeners();

    await _roomService.leaveRoom(_currentRoom!.roomCode, user);

    // Stop translation and cleanup
    if (_isTranslationActive) {
      await _stopTranslation();
    }

    await _roomSubscription?.cancel();
    _roomSubscription = null;

    _currentRoom = null;
    _currentUser = null;

    // Clear transcript when leaving room
    _conversationTranscript.clear();

    _isLoading = false;
    notifyListeners();
  }

  void _listenToRoomChanges(RoomCodes roomCode) {
    _roomSubscription?.cancel();
    _roomSubscription =
        _roomService.listenToRoom(roomCode).listen((updatedRoomData) async {
      if (updatedRoomData == null) {
        await _roomService.cancelRoomDisconnect(roomCode);

        await _stopTranslation();
        _currentRoom = null;
        _conversationTranscript.clear();

        notifyListeners();
        return;
      }
      final oldStatus = _currentRoom?.status;
      final newStatus = updatedRoomData?.status;
      final previousRoom = _currentRoom;
      final isHost = _currentUser?.userId == updatedRoomData?.host.userId;
      final isNowHost = _currentUser?.userId == updatedRoomData.host.userId;
      final wasGuest = _currentRoom?.host.userId != _currentUser?.userId;

      if (isNowHost && wasGuest && _currentRoom != null) {
        // Updated Host has now rights to delete the room.
        await _roomService.upgradeToHostDisconnect(roomCode);
      }

      _currentRoom = updatedRoomData;

      // Start LT Session when both users have joined
      // This triggers when:
      // 1. Host creates room (waiting) and guest joins (connected)
      // 2. Guest joins directly (oldStatus is null because _currentRoom was null)
      if ((oldStatus == RoomStatus.waiting || oldStatus == null) &&
          newStatus == RoomStatus.connected) {
        await _initializeTranslation(isHost);
      }
      // Start translation when partner added SessionID
      else if (oldStatus == RoomStatus.connected &&
          newStatus == RoomStatus.connected) {
        await _checkAndStartTranslation(isHost);
      }
      // Handle Partner leave room
      else if (oldStatus == RoomStatus.connected &&
          (newStatus == RoomStatus.waiting || newStatus == null)) {
        _currentRoom = previousRoom;
        await _stopTranslation();

        // Clear transcript when partner leaves
        _conversationTranscript.clear();

        _currentRoom = updatedRoomData;
      }

      notifyListeners();
    });
  }

  /// Initializes LT Session when both users joined.
  Future<void> _initializeTranslation(bool isHost) async {
    try {
      if (_currentUser == null || _currentRoom == null) {
        print("Cannot initialize: User or Room is null");
        return;
      }
      var status = await Permission.microphone.status;

      if (!status.isGranted) {
        status = await Permission.microphone.request();

        if (!status.isGranted) {
          notifyListeners();
          return;
        }
      }

      // Create LT Session
      _mySessionId = await _translatorService.initializeTranslation(
        currentUser: _currentUser!,
        roomData: _currentRoom!,
        isHost: isHost,
      );

      debugPrint("My LT session created: $_mySessionId");

      // 2. Save Session id to firebase
      await _roomService.updateSessionId(
        roomCode: _currentRoom!.roomCode,
        userId: _currentUser!.userId,
        sessionId: _mySessionId!,
        isHost: isHost,
      );

      // 3. Check if partners Session ID is available
      await _checkAndStartTranslation(isHost);

      _isTranslationActive = true;
      notifyListeners();
    } catch (e) {
      print("Error initializing translation: $e");
      notifyListeners();
    }
  }

  /// Checks if Partner has added Session ID and starts translation
  Future<void> _checkAndStartTranslation(bool isHost) async {
    if (_currentRoom == null || _mySessionId == null) return;

    // Prevents double translation
    if (_isTranslationActive && _translatorService.isTranslating) {
      return;
    }

    final partnerSessionId =
        isHost ? _currentRoom!.guestSessionId : _currentRoom!.hostSessionId;

    if (partnerSessionId != null && partnerSessionId.isNotEmpty) {
      // CRITICAL CHECK: Make sure we're not listening to our own session!
      if (partnerSessionId == _mySessionId) {
        debugPrint("ERROR: Partner session ID is the same as my session ID!");
        return;
      }

      debugPrint("Starting translation...");

      try {
        await _translatorService.startTranslation(partnerSessionId);
        await _startRecording(); // Start recording when translation starts
        _isTranslationActive = true;
        notifyListeners();
      } catch (e) {
        print("Error starting translation: $e");
      }
    } else {
      print("Waiting for partner's session ID...");
    }
  }

  /// Stops translation and saves recording
  Future<void> _stopTranslation() async {
    try {
      await _translatorService.stopTranslation();
      await _stopAndSaveRecording();
      _isTranslationActive = false;
      _mySessionId = null;
      notifyListeners();
    } catch (e) {
      print("Error stopping translation: $e");
    }
  }

  /// Starts Recordings and saves start time
  Future<void> _startRecording() async {
    if (_currentRoom == null || _currentUser == null) return;

    _startTime = DateTime.now();
    _isRecordingSaved = false; // Reset flag for new recording

    // Cache partner name now while room data is still complete
    final bool isHost = _currentRoom!.host.userId == _currentUser!.userId;
    _cachedPartnerName = isHost
        ? (_currentRoom!.guest?.username ?? "Guest")
        : _currentRoom!.host.username;

    await _translatorService.startConversationRecording();
  }

  /// Stops Recording and saves transcript
  Future<void> _stopAndSaveRecording() async {
    // Check if already saved to prevent duplicates or missing details
    if (_isRecordingSaved || _startTime == null || _cachedPartnerName == null) {
      return;
    }

    try {
      final endTime = DateTime.now();

      // Stop merged audio recording (mic + TTS)
      final audioPath = await _translatorService.stopConversationRecording();

      final String transcriptText = _conversationTranscript.join('\n');

      // Create Recording and save to local storage
      final recording = Recording(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: "Conversation with $_cachedPartnerName",
        partnerName: _cachedPartnerName!,
        startTime: _startTime!,
        endTime: endTime,
        isFavourite: false,
        transcript: transcriptText,
        audioFilePath: audioPath ?? "",
      );

      await _recordingViewModel.addRecording(recording);

      // Mark as saved AFTER successful save
      _isRecordingSaved = true;

      // Reset cached values
      _startTime = null;
      _cachedPartnerName = null;
    } catch (e) {
      print("Error saving recording: $e");
      // Reset on error too
      _startTime = null;
      _cachedPartnerName = null;
      _isRecordingSaved = false; // Allow retry on error
    }
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    _translatorService.dispose();
    super.dispose();
  }
}
