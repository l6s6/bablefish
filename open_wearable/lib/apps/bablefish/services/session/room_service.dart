import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';

/// A service to handle the room logic using Firebase and the Lecture Translator API.
class RoomService {
  late final FirebaseDatabase _database;
  ///testingDB parameter is here just for the purpose of unit testing.
  RoomService({FirebaseDatabase? testingDB}) {
    String? databaseUrl;
    try {
      if (dotenv.isInitialized) {
        databaseUrl = dotenv.env['FIREBASE_DATABASE_URL'];
      }
    } catch (e) {
      print('Error initializing dotenv: $e');
    }

    if (databaseUrl == null && testingDB == null) {
      throw Exception('FIREBASE_DATABASE_URL not loaded from env');
    }
    _database = testingDB ?? FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: databaseUrl,
    );
  }

  /// Creates a LT session and a Firebase room entry.
  Future<RoomData?> createRoom(User user) async {
    // If successful, try to find an available room in Firebase.
    final possibleRooms = List<RoomCodes>.from(RoomCodes.values)..shuffle();
    for (final roomCode in possibleRooms) {
      try {
        final roomRef = _database.ref('rooms/${roomCode.name}');
        final snapshot = await roomRef.get();

        if (!snapshot.exists) {
          RoomData roomData = RoomData(
            host: user,
            roomCode: roomCode,
          );
          // Delete Room Reference on disconnect
          await roomRef.onDisconnect().remove();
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
    User guest,
    RoomCodes roomCode,
  ) async {
    try {
      final roomRef = _database.ref('rooms/${roomCode.name}');
      final snapshot = await roomRef.get();

      if (!snapshot.exists) {
        return null;
      }

      final roomData =
          RoomData.fromJson(Map<String, dynamic>.from(snapshot.value as Map));

      // Check if room is full
      if (roomData.status != RoomStatus.waiting) {
        return null;
      }

      Map<String, Object?> disconnectUpdates = {
        'status': RoomStatus.waiting.name,
        'guestUserId': null,
        'guestUsername': null,
        'guestVolume': null,
        'guestLanguage': null,
        'guestSessionId': null,
        'guestAllowRecording': null,
      };

      await roomRef.onDisconnect().update(disconnectUpdates);

      roomData.guest = guest;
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

  Future<void> leaveRoom(RoomCodes roomCode, User user) async {
    try {
      final roomRef = _database.ref('rooms/${roomCode.name}');
      await roomRef.onDisconnect().cancel();
      final snapshot = await roomRef.get();

      if (snapshot.exists) {
        RoomData roomData = RoomData.fromJson(
          Map<String, dynamic>.from(snapshot.value as Map),
        );
        final isHost = roomData.host.userId == user.userId;

        if (roomData.status == RoomStatus.connected) {
          final Map<String, Object?> updates;
          if (isHost) {
            // Make guest the new host
            updates = {
              'hostUserId': roomData.guest?.userId,
              'hostSessionId': null,
              'hostUsername': roomData.guest?.username,
              'hostLanguage': roomData.guest?.language.name,
              'hostVolume': roomData.guest?.ttsVolume,
              'hostAllowRecording': roomData.guest?.allowRecording,
              'guestUserId': null,
              'guestSessionId': null,
              'guestUsername': null,
              'guestLanguage': null,
              'guestVolume': null,
              'guestAllowRecording': null,
              'status': RoomStatus.waiting.name,
            };
          } else {
            // Remove guest data and host data
            updates = {
              'hostSessionId': null,
              'guestUserId': null,
              'guestSessionId': null,
              'guestUsername': null,
              'guestLanguage': null,
              'guestVolume': null,
              'guestAllowRecording': null,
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

  /// Cancels any pending onDisconnect operations for the specified room.
  Future<void> cancelRoomDisconnect(RoomCodes roomCode) async {
    try {
      await _database.ref('rooms/${roomCode.name}').onDisconnect().cancel();
    } catch (e) {
      print('Error canceling disconnect: $e');
    }
  }

  /// Upgrades the Guest disconnect behavior to be the host disconnect behavior.
  Future<void> upgradeToHostDisconnect(RoomCodes roomCode) async {
    try {
      final roomRef = _database.ref('rooms/${roomCode.name}');
      // Delete old Guest Disconnect
      await roomRef.onDisconnect().cancel();
      // Set new Host Disconnect
      await roomRef.onDisconnect().remove();
    } catch (e) {
      print('Error upgrading disconnect: $e');
    }
  }

  /// Updates the LT session ID for a user in the room.
  ///
  /// [roomCode] - The room to update
  /// [userId] - The user whose session ID to update
  /// [sessionId] - The new LT session ID
  /// [isHost] - Whether the user is the host
  Future<void> updateSessionId({
    required RoomCodes roomCode,
    required String userId,
    required String sessionId,
    required bool isHost,
  }) async {
    try {
      final roomRef = _database.ref('rooms/${roomCode.name}');
      final fieldName = isHost ? 'hostSessionId' : 'guestSessionId';
      await roomRef.update({fieldName: sessionId});
    } catch (e) {
      rethrow;
    }
  }
}
