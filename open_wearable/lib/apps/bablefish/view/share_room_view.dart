import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/room_view_model.dart';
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

  // Layout constants
  static const double _kTopSpacing = 80.0;
  static const double _kHeaderBottomSpacing = 20.0;
  static const double _kQrCodeSize = 250.0;
  static const double _kQrToLabelSpacing = 40.0;
  static const double _kLabelToCodeSpacing = 8.0;
  static const double _kBottomSpacing = 20.0;

  // Text styling constants
  static const double _kHeaderFontSize = 18.0;
  static const FontWeight _kHeaderFontWeight = FontWeight.w500;
  static const double _kLabelFontSize = 20.0;
  static const FontWeight _kLabelFontWeight = FontWeight.w500;
  static const double _kCodeFontSize = 60.0;
  static const FontWeight _kCodeFontWeight = FontWeight.bold;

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
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final isLandscape = screenWidth > screenHeight;

    // Responsive sizing
    final qrSize =
        isLandscape ? (screenHeight * 0.4).clamp(150.0, 250.0) : _kQrCodeSize;

    final topSpacing = isLandscape ? 20.0 : _kTopSpacing;
    final qrToLabelSpacing = isLandscape ? 20.0 : _kQrToLabelSpacing;
    final codeFontSize = isLandscape ? 40.0 : _kCodeFontSize;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Share Room'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(height: topSpacing),
                const Text(
                  'Waiting for partner...',
                  style: TextStyle(
                    fontSize: _kHeaderFontSize,
                    fontWeight: _kHeaderFontWeight,
                  ),
                ),
                const SizedBox(height: _kHeaderBottomSpacing),
                QrImageView(
                  data: widget._roomCode.name,
                  version: QrVersions.auto,
                  size: qrSize,
                ),
                SizedBox(height: qrToLabelSpacing),
                const Text(
                  'Room Code',
                  style: TextStyle(
                    fontSize: _kLabelFontSize,
                    fontWeight: _kLabelFontWeight,
                  ),
                ),
                const SizedBox(height: _kLabelToCodeSpacing),
                Text(
                  widget._roomCode.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: codeFontSize,
                    fontWeight: _kCodeFontWeight,
                  ),
                ),
                const SizedBox(height: _kBottomSpacing),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
