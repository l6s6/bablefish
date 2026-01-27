import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/session/room_view_model.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// The page where the user can share the room code via codename or qr code.
/// Automatically closes when a partner joins the room.
class ShareRoomPage extends StatefulWidget {
  final RoomCodes _roomCode;
  const ShareRoomPage({super.key, required RoomCodes roomCode})
      : _roomCode = roomCode;

  @override
  State<ShareRoomPage> createState() => _ShareRoomPageState();
}

class _ShareRoomPageState extends State<ShareRoomPage> {
  RoomViewModel? _roomViewModel;
  bool _isClosing = false; // Flag to prevent multiple pop() calls

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Only set up listener once
    if (_roomViewModel == null) {
      _roomViewModel = context.read<RoomViewModel>();
      _roomViewModel!.addListener(_onRoomChanged);
    }
  }

  void _onRoomChanged() {
    // Check if widget is still mounted and not already closing
    if (!mounted || _isClosing) return;

    final room = _roomViewModel?.currentRoom;

    // Check if partner has joined (status changed to connected)
    if (room != null && room.status == RoomStatus.connected) {
      debugPrint("🎉 ShareRoomPage: Partner joined! Closing share page...");

      // Set flag to prevent multiple calls
      _isClosing = true;

      // Use post-frame callback to safely close after current frame
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pop();
        }
      });
    }
  }

  @override
  void dispose() {
    // Remove listener using the stored reference
    _roomViewModel?.removeListener(_onRoomChanged);
    super.dispose();
  }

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
            const SizedBox(height: 80),
            const Text(
              'Waiting for partner...',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 20),
            QrImageView(
              data: widget._roomCode.name,
              version: QrVersions.auto,
              size: 250.0,
            ),
            const SizedBox(height: 40),
            const Text(
              'Room Code',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Text(
              widget._roomCode.name.toUpperCase(),
              style: const TextStyle(fontSize: 60, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 32.0),
              child: Text(
                'This page will close automatically when your partner joins',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
