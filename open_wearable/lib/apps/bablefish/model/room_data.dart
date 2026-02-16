import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';

/// This class represents a room.
class RoomData {
  final User _host;
  String? _hostSessionId;
  User? _guest;
  String? _guestSessionId;

  final RoomCodes _roomCode;
  RoomStatus _status;

  User get host => _host;
  User? get guest => _guest;
  String? get hostSessionId => _hostSessionId;
  String? get guestSessionId => _guestSessionId;

  RoomCodes get roomCode => _roomCode;
  RoomStatus get status => _status;

  set guest(User? value) => _guest = value;
  set status(RoomStatus value) => _status = value;

  RoomData({
    required User host,
    required RoomCodes roomCode,
    String? hostSessionId,
    String? guestSessionId,
    User? guest,
    RoomStatus status = RoomStatus.waiting,
  })  : _host = host,
        _hostSessionId = hostSessionId,
        _guest = guest,
        _guestSessionId = guestSessionId,
        _roomCode = roomCode,
        _status = status;

  /// Creates a RoomData object from a JSON map.
  /// Throws a FormatException if the JSON map is invalid.
  factory RoomData.fromJson(Map<String, dynamic> json) {
    T parseEnum<T extends Enum>(List<T> values, String? name, T defaultValue) {
      if (name == null) return defaultValue;
      try {
        return values.byName(name);
      } catch (e) {
        return defaultValue;
      }
    }

    if (json['hostUserId'] == null) {
      throw const FormatException(
        "Invalid room data from Firebase: Missing required host fields.",
      );
    }

    return RoomData(
      host: User(
        userId: json['hostUserId'],
        username: json['hostUsername'],
        ltToken: json['hostLtToken'],
        allowRecording: json['hostAllowRecording'] ?? false,
        language: parseEnum(
          Languages.values,
          json['hostLanguage'],
          Languages.english,
        ),
        ttsVolume: json['hostVolume'],
      ),
      hostSessionId: json['hostSessionId'],
      guest: json['guestUserId'] != null
          ? User(
              userId: json['guestUserId'],
              username: json['guestUsername'] ?? '',
              ltToken: json['guestLtToken'],
              allowRecording: json['guestAllowRecording'] ?? false,
              language: parseEnum(
                Languages.values,
                json['guestLanguage'],
                Languages.english,
              ),
              ttsVolume: (json['guestVolume'] as num?)?.toInt() ?? 80,
            )
          : null,
      guestSessionId: json['guestSessionId'],
      roomCode: parseEnum(RoomCodes.values, json['roomCode'], RoomCodes.berlin),
      status: parseEnum(RoomStatus.values, json['status'], RoomStatus.waiting),
    );
  }

  /// Converts the object to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'hostUserId': host.userId,
      'hostUsername': host.username,
      'hostLanguage': host.language.name,
      'hostSessionId': _hostSessionId,
      'hostAllowRecording': host.allowRecording,
      'hostVolume': host.ttsVolume,
      'guestUserId': guest?.userId,
      'guestUsername': guest?.username,
      'guestLanguage': guest?.language.name,
      'guestVolume': guest?.ttsVolume,
      'guestSessionId': _guestSessionId,
      'guestAllowRecording': guest?.allowRecording ?? false,
      'roomCode': _roomCode.name,
      'status': _status.name,
    };
  }
}
