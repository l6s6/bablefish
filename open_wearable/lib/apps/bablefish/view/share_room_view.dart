import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// The page where the user can share the room code via codename or qr code.
class ShareRoomPage extends StatelessWidget {
  final RoomCodes _roomCode;
  const ShareRoomPage({super.key, required RoomCodes roomCode})
      : _roomCode = roomCode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Share Room'),
      ),
      body: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(height: 100),
            QrImageView(
              data: _roomCode.name,
              version: QrVersions.auto,
              size: 250.0,
            ),
            SizedBox(height: 75),
            const Text(
              'Room Code',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
            ),
            Text(
              _roomCode.name.toUpperCase(),
              style: TextStyle(fontSize: 60, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
