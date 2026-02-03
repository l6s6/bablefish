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
      debugPrint("RoomViewModel: Transcript updated: $text");
      _conversationTranscript.add(text);
      debugPrint(
          "RoomViewModel: Transcript now has ${_conversationTranscript.length} items");
      notifyListeners();
    };

    // Callback für Status-Updates
    _translatorService.onStatusChanged = (status) {
      debugPrint("RoomViewModel: Status: $status");
      notifyListeners();
    };

    // Callback für Partner-Speaking-Updates
    _translatorService.onPartnerSpeakingChanged = (isSpeaking) {
      debugPrint("RoomViewModel: Partner speaking: $isSpeaking");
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

    // Stop translation and cleanup
    if (_isTranslationActive) {
      await _stopTranslation();
    }

    // Leave room on Firebase
    await _roomService.leaveRoom(_currentRoom!.roomCode, user);

    // Cancel room subscription
    await _roomSubscription?.cancel();
    _roomSubscription = null;

    // Reset all state
    _currentRoom = null;
    _currentUser = null;
    _mySessionId = null;
    _isTranslationActive = false;
    _isRecordingSaved = false; // Reset recording flag
    _startTime = null;
    _cachedPartnerName = null;

    // Clear transcript when leaving room
    _conversationTranscript.clear();
    debugPrint("🗑️ Transcript cleared");

    _isLoading = false;
    notifyListeners();

    debugPrint("Room left successfully - all state reset");
  }

  void _listenToRoomChanges(RoomCodes roomCode) {
    _roomSubscription?.cancel();
    _roomSubscription =
        _roomService.listenToRoom(roomCode).listen((updatedRoomData) async {
      final oldStatus = _currentRoom?.status;
      final newStatus = updatedRoomData?.status;
      final previousRoom = _currentRoom;

      // Check if we were swapped from Guest to Host (when original host left)
      final wasHost = _currentUser?.userId == _currentRoom?.host.userId;
      final isHost = _currentUser?.userId == updatedRoomData?.host.userId;
      final wasSwappedToHost = !wasHost && isHost;

      _currentRoom = updatedRoomData;

      // SPECIAL CASE: Handle host swap scenario
      if (wasSwappedToHost &&
          oldStatus == RoomStatus.connected &&
          newStatus == RoomStatus.waiting) {
        debugPrint("🔄 I was swapped from Guest to Host! Original host left.");
        debugPrint("   My role changed: Guest → Host");
        debugPrint(
            "   My old guest session is now in host slot: ${_currentRoom!.hostSessionId}");
        debugPrint(
            "   Need to clear state for fresh initialization when new guest joins");

        // Stop current translation first
        if (_isTranslationActive) {
          await _stopTranslation();
        }

        // IMPORTANT: Clear session ID to force new session creation with correct language config
        // The old guest session is configured for guest->host translation
        // but now we're host and need host->guest translation
        debugPrint(
            "   Clearing session ID to force new session with correct host config");
        _mySessionId = null;
        _isTranslationActive = false;

        // Clear transcript when partner leaves
        _conversationTranscript.clear();
        debugPrint("🗑️ Transcript cleared (host left, I became host)");

        notifyListeners();
        return;
      }

      // Start LT Session when both users have joined
      // This triggers when:
      // 1. Host creates room (waiting) and guest joins (connected)
      // 2. Guest joins directly (oldStatus is null because _currentRoom was null)
      // 3. New guest joins after host swap (I became host, now guest joins)
      if ((oldStatus == RoomStatus.waiting || oldStatus == null) &&
          newStatus == RoomStatus.connected) {
        debugPrint("🎯 Both users connected! Initializing translation...");

        // Special check: If I was swapped to host and now guest joins,
        // I need to reinitialize with my new host role
        if (wasSwappedToHost || (_mySessionId == null && isHost)) {
          debugPrint("🔄 Reinitializing as new host after swap...");
        }

        await _initializeTranslation(isHost);
      }
      // Start translation when partner added SessionID
      else if (oldStatus == RoomStatus.connected &&
          newStatus == RoomStatus.connected) {
        await _checkAndStartTranslation(isHost);
      }
      // Handle Partner leave room (normal case - not host swap)
      else if (oldStatus == RoomStatus.connected &&
          (newStatus == RoomStatus.waiting || newStatus == null) &&
          !wasSwappedToHost) {
        debugPrint("🛑 Partner left. Stopping translation...");
        _currentRoom = previousRoom;
        await _stopTranslation();

        // Clear transcript when partner leaves
        _conversationTranscript.clear();
        debugPrint("🗑️ Transcript cleared (partner left)");

        _currentRoom = updatedRoomData;
      }

      notifyListeners();
    });
  }

  /// Initializes LT Session when both users joined.
  Future<void> _initializeTranslation(bool isHost) async {
    try {
      if (_currentUser == null || _currentRoom == null) {
        debugPrint("Cannot initialize: User or Room is null");
        return;
      }

      // Special handling for host swap scenario
      final mySessionMatchesHostSlot =
          isHost && _mySessionId == _currentRoom!.hostSessionId;
      final needsNewSession =
          _mySessionId == null || (!mySessionMatchesHostSlot && isHost);

      // CRITICAL: Ensure we're starting fresh (but preserve session ID after host swap)
      if (_isTranslationActive ||
          (needsNewSession && !mySessionMatchesHostSlot)) {
        debugPrint(
            "⚠️ Translation state not clean! Active: $_isTranslationActive, SessionID: $_mySessionId");
        debugPrint("   Host slot has: ${_currentRoom!.hostSessionId}");
        debugPrint("   Guest slot has: ${_currentRoom!.guestSessionId}");
        debugPrint(
            "   My session matches host slot: $mySessionMatchesHostSlot");
        debugPrint("🧹 Cleaning up before re-initialization...");

        // Only null out session ID if we don't have a valid post-swap match
        if (!mySessionMatchesHostSlot) {
          await _stopTranslation();
          _mySessionId = null;
        } else {
          // After host swap - keep the session ID but stop translation
          await _translatorService.stopTranslation();
          _isTranslationActive = false;
        }

        // Short delay to ensure cleanup completes
        await Future.delayed(const Duration(milliseconds: 200));
        debugPrint("✅ Cleanup complete, proceeding with fresh initialization");
      }

      debugPrint("🚀 Initializing LT translation session...");
      debugPrint(
          "   User: ${_currentUser!.username} (${_currentUser!.userId})");
      debugPrint("   Room: ${_currentRoom!.roomCode.name}");
      debugPrint("   Is Host: $isHost");
      debugPrint("   Current room session IDs:");
      debugPrint("     Host: ${_currentRoom!.hostSessionId}");
      debugPrint("     Guest: ${_currentRoom!.guestSessionId}");

      // Checks Mic. permissions
      debugPrint("🎤 Checking microphone permission...");
      var status = await Permission.microphone.status;

      if (!status.isGranted) {
        debugPrint("Requesting microphone permission...");
        status = await Permission.microphone.request();

        if (!status.isGranted) {
          debugPrint("❌ Microphone permission denied");
          _updateStatus("Microphone permission denied");
          return;
        }
      }

      debugPrint("✅ Microphone permission granted");

      debugPrint("🚀 Initializing LT translation session...");

      // Check if we already have a valid session after host swap
      // BUT: After host swap, we need a NEW session with correct language config
      // because the old guest session was configured for guest->host translation
      // but now we're the host and need host->guest translation
      if (mySessionMatchesHostSlot) {
        debugPrint("🔄 Detected session after host swap: $_mySessionId");
        debugPrint("   BUT this session has wrong language configuration!");
        debugPrint(
            "   Need to create new session with correct host role config");
        _mySessionId = null; // Force new session creation
      }

      // Create new LT Session if we don't have one or reinit failed
      if (_mySessionId == null) {
        _mySessionId = await _translatorService.initializeTranslation(
          currentUser: _currentUser!,
          roomData: _currentRoom!,
          isHost: isHost,
        );
        debugPrint("✅ My LT session created: $_mySessionId");
      } else {
        debugPrint("✅ Using existing session: $_mySessionId");
      }

      debugPrint("📋 TranslatorService: My session ID: $_mySessionId");

      // 2. Save Session id to firebase
      await _roomService.updateSessionId(
        roomCode: _currentRoom!.roomCode,
        userId: _currentUser!.userId,
        sessionId: _mySessionId!,
        isHost: isHost,
      );

      debugPrint("Session ID saved to Firebase");

      // 3. Check if partners Session ID is available
      await _checkAndStartTranslation(isHost);

      _isTranslationActive = true;
      notifyListeners();
    } catch (e) {
      debugPrint("Error initializing translation: $e");
      _updateStatus("Error: $e");
    }
  }

  void _updateStatus(String status) {
    debugPrint("RoomViewModel: Status update: $status");
    notifyListeners();
  }

  /// Checks if Partner has added Session ID and starts translation
  Future<void> _checkAndStartTranslation(bool isHost) async {
    if (_currentRoom == null || _mySessionId == null) {
      debugPrint("⚠️ Cannot start translation: Missing room or session ID");
      return;
    }

    // Prevents double translation
    if (_isTranslationActive && _translatorService.isTranslating) {
      debugPrint("⚠️ Translation already active, skipping duplicate start");
      return;
    }

    final partnerSessionId =
        isHost ? _currentRoom!.guestSessionId : _currentRoom!.hostSessionId;

    debugPrint("🔍 Session ID Check:");
    debugPrint("   My Session ID: $_mySessionId");
    debugPrint("   Partner Session ID: $partnerSessionId");
    debugPrint("   Am I host: $isHost");
    debugPrint("   Host Session ID in room: ${_currentRoom!.hostSessionId}");
    debugPrint("   Guest Session ID in room: ${_currentRoom!.guestSessionId}");

    // IMPORTANT: Check for host swap scenario
    // If I'm host now but my session ID is in the guest slot, it means:
    // 1. I was originally a guest
    // 2. Original host left and I got promoted
    // 3. Firebase swapped sessions: my old guest session → new host session
    if (isHost &&
        _currentRoom!.hostSessionId == _mySessionId &&
        _currentRoom!.guestSessionId != null) {
      debugPrint("🔄 Detected host swap scenario!");
      debugPrint("   My session ID is now in host slot (was guest before)");
      debugPrint("   Partner session is in guest slot");

      // In this case, the partner session ID is correct for listening
      // But we need to ensure we're listening to the RIGHT session
    }

    if (partnerSessionId != null && partnerSessionId.isNotEmpty) {
      debugPrint("🎵 Partner session ID found: $partnerSessionId");

      // CRITICAL CHECK: Make sure we're not listening to our own session!
      if (partnerSessionId == _mySessionId) {
        debugPrint("❌ ERROR: Partner session ID is the same as my session ID!");
        debugPrint("   This would create a loop! Aborting translation start.");
        return;
      }

      debugPrint("🎙️ Starting translation...");
      debugPrint("   Sending audio to: $_mySessionId");
      debugPrint("   Listening to partner: $partnerSessionId");

      try {
        await _translatorService.startTranslation(partnerSessionId);
        await _startRecording(); // Start recording when translation starts
        debugPrint("✅ Translation started successfully!");
        _isTranslationActive = true;
        notifyListeners();
      } catch (e) {
        debugPrint("❌ Error starting translation: $e");
        // Reset state on error to allow retry
        _isTranslationActive = false;
        notifyListeners();
      }
    } else {
      debugPrint("⏳ Waiting for partner's session ID...");
      debugPrint("   Current partner session value: '$partnerSessionId'");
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
      debugPrint("❌ Error stopping translation: $e");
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
    debugPrint("📝 Recording started at: $_startTime");
    debugPrint("📝 Partner name cached: $_cachedPartnerName");
  }

  /// Stops Recording and saves transcript
  Future<void> _stopAndSaveRecording() async {
    // Guard: Check if already saved to prevent duplicates
    if (_isRecordingSaved) {
      debugPrint("⚠️ Recording already saved, skipping duplicate save");
      return;
    }

    if (_startTime == null || _cachedPartnerName == null) {
      debugPrint(
          "⚠️ Cannot save recording: missing start time or partner name");
      debugPrint("   _startTime: $_startTime");
      debugPrint("   _cachedPartnerName: $_cachedPartnerName");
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

      debugPrint("✅ Recording saved: ${recording.title}");
      debugPrint("   Transcript length: ${transcriptText.length} characters");
      debugPrint(
          "   Duration: ${endTime.difference(_startTime!).inMinutes} minutes");

      // Reset cached values
      _startTime = null;
      _cachedPartnerName = null;
    } catch (e) {
      debugPrint("❌ Error saving recording: $e");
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
