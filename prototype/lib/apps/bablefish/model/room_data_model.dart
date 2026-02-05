import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';

/// This class represents a room.
class RoomData {
  final String _hostUserId;
  final String _hostSessionId;
  final String _hostUsername;
  final Languages _hostLanguage;

  final RoomCodes _roomCode;
  RoomStatus _status;

  String? _guestUserId;
  String? _guestSessionId;
  String? _guestUsername;
  Languages? _guestLanguage;

  String get hostUserId => _hostUserId;
  String get hostSessionId => _hostSessionId;
  String get hostUsername => _hostUsername;
  Languages get hostLanguage => _hostLanguage;
  RoomCodes get roomCode => _roomCode;
  String? get guestUserId => _guestUserId;
  String? get guestSessionId => _guestSessionId;
  String? get guestUsername => _guestUsername;
  Languages? get guestLanguage => _guestLanguage;
  RoomStatus get status => _status;

  set guestUserId(String? value) => _guestUserId = value;
  set guestSessionId(String? value) => _guestSessionId = value;
  set guestUsername(String? value) => _guestUsername = value;
  set guestLanguage(Languages? value) => _guestLanguage = value;
  set status(RoomStatus value) => _status = value;

  RoomData({
    required String hostUserId,
    required String hostSessionId,
    required String hostUsername,
    required Languages hostLanguage,
    required RoomCodes roomCode,
    String? guestUserId,
    String? guestSessionId,
    String? guestUsername,
    Languages? guestLanguage,
    RoomStatus status = RoomStatus.waiting,
  })  : _hostUserId = hostUserId,
        _hostSessionId = hostSessionId,
        _hostUsername = hostUsername,
        _hostLanguage = hostLanguage,
        _roomCode = roomCode,
        _guestUserId = guestUserId,
        _guestSessionId = guestSessionId,
        _guestUsername = guestUsername,
        _guestLanguage = guestLanguage,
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

    if (json['hostUserId'] == null ||
        json['hostSessionId'] == null ||
        json['hostUsername'] == null) {
      throw const FormatException(
        "Invalid room data from Firebase: Missing required host fields.",
      );
    }

    return RoomData(
      hostUserId: json['hostUserId'],
      hostSessionId: json['hostSessionId'],
      hostUsername: json['hostUsername'],
      hostLanguage:
          parseEnum(Languages.values, json['hostLanguage'], Languages.english),
      roomCode: parseEnum(RoomCodes.values, json['roomCode'], RoomCodes.berlin),
      guestUserId: json['guestUserId'],
      guestSessionId: json['guestSessionId'],
      guestUsername: json['guestUsername'],
      guestLanguage: json['guestLanguage'] != null
          ? parseEnum(
              Languages.values,
              json['guestLanguage'],
              Languages.english,
            )
          : null,
      status: parseEnum(RoomStatus.values, json['status'], RoomStatus.waiting),
    );
  }

  /// Converts the object to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'hostUserId': _hostUserId,
      'hostSessionId': _hostSessionId,
      'hostUsername': _hostUsername,
      'hostLanguage': _hostLanguage.name,
      'roomCode': _roomCode.name,
      'guestUserId': _guestUserId,
      'guestSessionId': _guestSessionId,
      'guestUsername': _guestUsername,
      'guestLanguage': _guestLanguage?.name,
      'status': _status.name,
    };
  }
}
