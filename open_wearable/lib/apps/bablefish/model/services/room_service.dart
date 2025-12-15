import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data_model.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/services/lecture_translator_service.dart';
import 'package:open_wearable/apps/bablefish/model/user_settings_model.dart';

/// A service to handle the room logic using Firebase and the Lecture Translator API.
class RoomService {
  final FirebaseDatabase _database = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL:
        'https://bablefish-c54ab-default-rtdb.europe-west1.firebasedatabase.app',
  );
  final LectureTranslatorService _ltService = LectureTranslatorService();

  /// Creates a LT session and a Firebase room entry.
  Future<RoomData?> createRoom(UserSettings user, String sessionID) async {
    /*
    // First, get a session ID from the Lecture Translator.
    final ltIds = await _ltService.startSession();
    if (ltIds == null) {
      print('Failed to create LT session, aborting room creation.');
      return null;
    }
        */

    // If successful, try to find an available room in Firebase.
    final possibleRooms = List<RoomCodes>.from(RoomCodes.values)..shuffle();
    for (final roomCode in possibleRooms) {
      try {
        final roomRef = _database.ref('rooms/${roomCode.name}');
        final snapshot = await roomRef.get();

        if (!snapshot.exists) {
          RoomData roomData = RoomData(
            hostUserId: user.userId,
            hostSessionId: sessionID, // Use the real session ID.
            hostUsername: user.username,
            hostLanguage: user.language,
            roomCode: roomCode,
          );
          await roomRef.set(roomData.toJson());
          return roomData;
        }
      } catch (e) {
        print('Error checking or creating room ${roomCode.name}: $e');
      }
    }
    print('Failed to create room: All possible rooms are currently taken.');
    return null;
  }

  /// Creates a LT session and joins an existing Firebase room.
  Future<RoomData?> joinRoom(
    UserSettings user,
    String sessionID,
    RoomCodes roomCode,
  ) async {
    /*
    // First, get a session ID for the guest.
    final ltIds = await _ltService.startSession();
    if (ltIds == null) {
      print('Failed to create LT session, aborting room joining.');
      return nu
      ll;
    }
     */

    try {
      final roomRef = _database.ref('rooms/${roomCode.name}');
      final snapshot = await roomRef.get();

      if (!snapshot.exists) {
        return null;
      }

      final roomData =
          RoomData.fromJson(Map<String, dynamic>.from(snapshot.value as Map));
      if (roomData.status != RoomStatus.waiting) {
        return null; // Room is full.
      }

      // Update the room with guest info and the real session ID.
      roomData.guestUserId = user.userId;
      roomData.guestSessionId = sessionID;
      roomData.guestUsername = user.username;
      roomData.guestLanguage = user.language;
      roomData.status = RoomStatus.connected;

      await roomRef.update(roomData.toJson());
      return roomData;
    } catch (e) {
      print('Error joining room: $e');
      return null;
    }
  }

  Stream<RoomData?> listenToRoom(RoomCodes roomCode) {
    final roomRef = _database.ref('rooms/${roomCode.name}');
    return roomRef.onValue.map((event) {
      if (event.snapshot.exists) {
        return RoomData.fromJson(
          Map<String, dynamic>.from(event.snapshot.value as Map),
        );
      }
      return null;
    });
  }

  Future<void> leaveRoom(RoomCodes roomCode, UserSettings user) async {
    try {
      final roomRef = _database.ref('rooms/${roomCode.name}');
      final snapshot = await roomRef.get();

      if (snapshot.exists) {
        RoomData roomData = RoomData.fromJson(
          Map<String, dynamic>.from(snapshot.value as Map),
        );
        final isHost = roomData.hostUserId == user.userId;

        if (roomData.status == RoomStatus.connected) {
          final Map<String, Object?> updates;
          if (isHost) {
            updates = {
              'hostUserId': roomData.guestUserId,
              'hostSessionId': roomData.guestSessionId,
              'hostUsername': roomData.guestUsername,
              'hostLanguage': roomData.guestLanguage?.name,
              'guestUserId': null,
              'guestSessionId': null,
              'guestUsername': null,
              'guestLanguage': null,
              'status': RoomStatus.waiting.name,
            };
          } else {
            updates = {
              'guestUserId': null,
              'guestSessionId': null,
              'guestUsername': null,
              'guestLanguage': null,
              'status': RoomStatus.waiting.name,
            };
          }
          await roomRef.update(updates);
        } else {
          _deleteRoom(roomCode);
        }
      }
    } catch (e) {
      print('Error leaving room: $e');
    }
  }

  /// Fetches the data for a room once.
  Future<RoomData?> getRoom(RoomCodes roomCode) async {
    try {
      final snapshot = await _database.ref('rooms/${roomCode.name}').get();
      if (snapshot.exists) {
        return RoomData.fromJson(
            Map<String, dynamic>.from(snapshot.value as Map));
      }
      return null;
    } catch (e) {
      print('Error getting room: $e');
      return null;
    }
  }

  /// Deletes a room entry from the database.
  Future<void> _deleteRoom(RoomCodes roomCode) async {
    try {
      await _database.ref('rooms/${roomCode.name}').remove();
    } catch (e) {
      print('Error deleting room: $e');
    }
  }

  /// Cleans up the Lecture Translator service resources.
  void dispose() {
    _ltService.dispose();
  }
}
