import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/session/room_service.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';

/// ViewModel for managing Firebase room state.
///
/// Handles:
/// - Creating and joining rooms
/// - Listening to room changes from Firebase
/// - Leaving rooms
///
/// Delegates conversation/translation logic to ConversationViewModel.
class RoomViewModel extends ChangeNotifier {
  static const String _kDefaultGuest = "Guest";
  final RoomService _roomService;
  final ConversationViewModel _conversationViewModel;

  User? _currentUser;
  RoomData? _currentRoom;
  bool _isLoading = false;

  StreamSubscription<RoomData?>? _roomSubscription;

  RoomViewModel({
    required RoomService roomService,
    required ConversationViewModel conversationViewModel,
  })  : _roomService = roomService,
        _conversationViewModel = conversationViewModel {
    _setupConversationCallbacks();
  }

  // Getters for View
  User? get currentUser => _currentUser;
  RoomData? get currentRoom => _currentRoom;
  bool get isLoading => _isLoading;
  ConversationViewModel get conversationViewModel => _conversationViewModel;

  /// Returns true if the user is currently in a room
  bool get isInRoom => _currentRoom != null;

  /// Setup callback for session ID updates from ConversationViewModel
  void _setupConversationCallbacks() {
    _conversationViewModel.onSessionIdCreated = (sessionId) async {
      if (_currentRoom == null || _currentUser == null) return;

      final isHost = _currentUser!.userId == _currentRoom!.host.userId;

      await _roomService.updateSessionId(
        roomCode: _currentRoom!.roomCode,
        userId: _currentUser!.userId,
        sessionId: sessionId,
        isHost: isHost,
      );

      debugPrint('RoomViewModel: Session ID saved to Firebase: $sessionId');
    };
  }

  /// Create a new room as host.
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

  /// Join an existing room as guest.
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
      debugPrint('RoomViewModel: Room code not found: $roomCode');
    }

    if (currentRoom == null) {
      _isLoading = false;
      notifyListeners();
      return false;
    }

    _isLoading = false;
    notifyListeners();

    return _currentRoom != null;
  }

  /// Leave the current room.
  Future<void> leaveRoom(User user) async {
    if (!isInRoom) return;

    _isLoading = true;
    notifyListeners();

    // Cancel subscription first to prevent duplicate stopConversation calls
    await _roomSubscription?.cancel();
    _roomSubscription = null;

    await _roomService.leaveRoom(_currentRoom!.roomCode, user);

    // Stop conversation and cleanup
    if (_conversationViewModel.isTranslationActive) {
      await _conversationViewModel.stopConversation();
    }

    _currentRoom = null;
    _currentUser = null;

    // Clear transcript when leaving room
    _conversationViewModel.clearTranscript();

    _isLoading = false;
    notifyListeners();
  }

  /// Listen to room changes from Firebase.
  void _listenToRoomChanges(RoomCodes roomCode) {
    _roomSubscription?.cancel();
    _roomSubscription =
        _roomService.listenToRoom(roomCode).listen((updatedRoomData) async {
      if (updatedRoomData == null) {
        await _roomService.cancelRoomDisconnect(roomCode);
        if (_conversationViewModel.isTranslationActive) {
          await _conversationViewModel.stopConversation();
        }
        _currentRoom = null;
        _conversationViewModel.clearTranscript();
        notifyListeners();
        return;
      }

      final oldStatus = _currentRoom?.status;
      final newStatus = updatedRoomData.status;
      final previousRoom = _currentRoom;
      final isHost = _currentUser?.userId == updatedRoomData.host.userId;
      final isNowHost = _currentUser?.userId == updatedRoomData.host.userId;
      final wasGuest = _currentRoom?.host.userId != _currentUser?.userId;

      if (isNowHost && wasGuest && _currentRoom != null) {
        await _roomService.upgradeToHostDisconnect(roomCode);
      }

      _currentRoom = updatedRoomData;

      // Both users joined - start conversation
      if ((oldStatus == RoomStatus.waiting || oldStatus == null) &&
          newStatus == RoomStatus.connected) {
        await _initializeConversation(isHost);
      }
      // Partner added session ID - start listening
      else if (oldStatus == RoomStatus.connected &&
          newStatus == RoomStatus.connected) {
        await _checkAndStartListening(isHost);
      }
      // Partner left room
      else if (oldStatus == RoomStatus.connected &&
          newStatus == RoomStatus.waiting) {
        _currentRoom = previousRoom;
        if (_conversationViewModel.isTranslationActive) {
          await _conversationViewModel.stopConversation();
        }
        _conversationViewModel.clearTranscript();
        _currentRoom = updatedRoomData;
      }

      notifyListeners();
    });
  }

  /// Initialize conversation when both users have joined.
  Future<void> _initializeConversation(bool isHost) async {
    if (_currentUser == null || _currentRoom == null) {
      debugPrint('RoomViewModel: Cannot initialize - User or Room is null');
      return;
    }

    // Determine partner name
    final partnerName = isHost
        ? (_currentRoom!.guest?.username ?? _kDefaultGuest)
        : _currentRoom!.host.username;

    // Start conversation in ConversationViewModel
    await _conversationViewModel.startConversation(
      currentUser: _currentUser!,
      roomData: _currentRoom!,
      isHost: isHost,
      partnerName: partnerName,
    );

    // Check if partner's session ID is already available
    await _checkAndStartListening(isHost);
  }

  /// Check if partner has session ID and start listening.
  Future<void> _checkAndStartListening(bool isHost) async {
    if (_currentRoom == null || _conversationViewModel.mySessionId == null) {
      return;
    }

    final partnerSessionId =
        isHost ? _currentRoom!.guestSessionId : _currentRoom!.hostSessionId;

    if (partnerSessionId != null && partnerSessionId.isNotEmpty) {
      debugPrint('RoomViewModel: Partner session found: $partnerSessionId');

      await _conversationViewModel.startListeningToPartner(
        partnerSessionId,
        _currentUser?.ltToken,
      );
    } else {
      debugPrint("RoomViewModel: Waiting for partner's session ID...");
    }
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    super.dispose();
  }
}
