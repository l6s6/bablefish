import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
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
  static const double _kCodeFontSize = 40.0;
  static const FontWeight _kCodeFontWeight = FontWeight.bold;

  @override
  void dispose() {
    // Remove listener using the stored reference
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(height: _kTopSpacing),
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
                size: _kQrCodeSize,
              ),
              SizedBox(height: _kQrToLabelSpacing),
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
                  fontSize: _kCodeFontSize,
                  fontWeight: _kCodeFontWeight,
                ),
              ),
              const SizedBox(height: _kBottomSpacing),
            ],
          ),
        ),
      ),
    );
  }
}
