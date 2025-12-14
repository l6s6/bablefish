import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data_model.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user_settings_model.dart';

/// A service to handle the room logic using Firebase Realtime Database.
/// This class is responsible for creating, joining, and managing rooms.
class RoomService {
  // Explicitly set the database URL to the correct region.
  final FirebaseDatabase _database = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL:
        'https://bablefish-c54ab-default-rtdb.europe-west1.firebasedatabase.app',
  );

  /// Creates a new room entry by trying random room codes until an available one is found.
  /// Returns the RoomData on success, null on failure (e.g., all rooms are taken).
  Future<RoomData?> createRoom(
    UserSettings user,
    String hostSessionId,
  ) async {
    // Create a shuffled list of all possible room codes to try them randomly.
    final possibleRooms = List<RoomCodes>.from(RoomCodes.values)..shuffle();

    for (final roomCode in possibleRooms) {
      try {
        final roomRef = _database.ref('rooms/${roomCode.name}');
        final snapshot = await roomRef.get();

        // If the room doesn't exist, it's available.
        if (!snapshot.exists) {
          // Create the room data.
          RoomData roomData = RoomData(
            hostUserId: user.userId,
            hostSessionId: hostSessionId,
            hostUsername: user.username,
            hostLanguage: user.language,
            roomCode: roomCode,
          );

          // Set the data in Firebase and return the successful RoomData object.
          await roomRef.set(roomData.toJson());
          return roomData;
        }
        // If snapshot.exists is true, this room is taken. The loop will continue.
      } catch (e) {
        print('Error checking or creating room ${roomCode.name}: $e');
        // Continue to the next room code in case of a transient error.
      }
    }

    // If the loop completes, it means no available room was found.
    print('Failed to create room: All possible rooms are currently taken.');
    return null;
  }

  /// Allows a guest to join an existing room.
  /// Returns the complete RoomData on success, null on failure.
  Future<RoomData?> joinRoom(
    UserSettings user,
    RoomCodes roomCode,
  ) async {
    try {
      final roomRef = _database.ref('rooms/${roomCode.name}');
      final snapshot = await roomRef.get();

      if (!snapshot.exists) {
        // Room does not exist
        return null;
      }

      final roomData =
          RoomData.fromJson(Map<String, dynamic>.from(snapshot.value as Map));
      if (roomData.status != RoomStatus.waiting) {
        print("room full");
        // Room is already full
        return null;
      }

      // Update the room with guest info
      roomData.guestUserId = user.userId;
      roomData.guestSessionId = "guestSessionId"; //TODO LT: user.language.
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

  /// Listens for changes to a specific room.
  /// This is for example used by the host to wait for a guest.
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

  /// Handles the user leaving a room.
  /// If the user is the last one in the room, it deletes the room.
  Future<void> leaveRoom(RoomCodes roomCode, UserSettings user) async {
    try {
      final roomRef = _database.ref('rooms/${roomCode.name}');
      final snapshot = await roomRef.get();

      if (snapshot.exists) {
        RoomData roomData = RoomData.fromJson(
          Map<String, dynamic>.from(snapshot.value as Map),
        );

        final isHost = roomData.hostUserId == user.userId;

        // Check if two people are Connected
        if (roomData.status == RoomStatus.connected) {
          final Map<String, Object?> updates;
          if (isHost) {
            // Make the guest the host and remove their info
            updates = <String, Object?>{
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
            print("room guest");
            // Remove guest info
            updates = <String, Object?>{
              'guestUserId': null,
              'guestSessionId': null,
              'guestUsername': null,
              'guestLanguage': null,
              'status': RoomStatus.waiting.name,
            };
          }

          await roomRef.update(updates);
        } else {
          // Delete room if last person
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
          Map<String, dynamic>.from(snapshot.value as Map),
        );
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
}
