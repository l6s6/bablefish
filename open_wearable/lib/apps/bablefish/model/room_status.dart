/// Represents the connection state of a translation room.
enum RoomStatus {
  /// The room has been created by a host and is waiting for a guest to join.
  waiting,

  /// A guest has joined and both users are actively connected.
  connected
}
