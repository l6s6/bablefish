import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:open_wearable/apps/bablefish/view/conversation_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/preferences/settings_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/session/room_view_model.dart';
import 'package:provider/provider.dart';

/// View for joining an existing conversation room.
///
/// Provides two methods to join a room:
/// 1. QR code scanning using the device camera
/// 2. Manual entry of the room code via text field
///
/// On successful join, navigates to the ConversationPage.
class JoinRoomPage extends StatefulWidget {
  const JoinRoomPage({super.key});

  @override
  State<JoinRoomPage> createState() => _JoinRoomPageState();
}

class _JoinRoomPageState extends State<JoinRoomPage> {
  final TextEditingController _manualController = TextEditingController();
  final MobileScannerController _cameraController = MobileScannerController();
  bool _isScanning = true; // Flag to prevent multiple scans
  bool _isLoading = false; // Flag to show loading indicator during join

  @override
  void dispose() {
    _manualController.dispose();
    _cameraController.dispose();
    super.dispose();
  }

  /// Callback triggered when a QR code is detected by the camera.
  ///
  /// Extracts the room code from the barcode and initiates the join process.
  /// Uses [_isScanning] flag to prevent processing multiple detections.
  void _onCodeDetected(BarcodeCapture capture) {
    if (!_isScanning) return;
    final String? code = capture.barcodes.first.rawValue;
    if (code != null) {
      setState(() {
        _isScanning = false;
      });
      _joinRoom(code);
    }
  }

  /// Attempts to join a room with the provided room code.
  ///
  /// Calls the RoomViewModel to perform the join operation.
  /// On success, navigates to ConversationPage and clears navigation stack.
  /// Shows loading indicator during the process.
  void _joinRoom(String roomCode) async {
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final userSettings = settingsViewModel.user;

    setState(() {
      _isLoading = true;
    });

    final success = await roomViewModel.joinRoom(
      roomCode,
      userSettings,
    );

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    if (success) {
      // Clear navigation stack and navigate to conversation
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (context) => const ConversationPage(),
        ),
        (Route<dynamic> route) => false,
      );
    } else {
      // Show error message and allow re-scanning
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dieser Raum existiert nicht.'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() {
        _isScanning = true;
      });
    }
  }

  /// Validates and submits the manually entered room code.
  ///
  /// Trims whitespace and checks if the code is non-empty before joining.
  void _submitManualCode() {
    final code = _manualController.text.trim().toLowerCase();
    if (code.isNotEmpty) {
      _joinRoom(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Join Room'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // QR code scanner window
            Container(
              height: 350,
              width: 350,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.blue, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: MobileScanner(
                  controller: _cameraController,
                  onDetect: _onCodeDetected,
                ),
              ),
            ),
            const SizedBox(height: 40),
            // Divider with "OR" text
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 5),
                  child: Text(
                    'OR',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 20),
            // Manual entry section
            const Text(
              'Input room code manually:',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            // Text field for manual code entry
            TextField(
              controller: _manualController,
              onSubmitted: (input) =>
                  _submitManualCode(), // Allow submission via keyboard enter
              decoration: InputDecoration(
                hintText: 'Enter code here',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                // Clear button to reset input
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: _manualController.clear,
                ),
              ),
            ),
            const SizedBox(height: 50),
            // Show loading indicator or join button
            if (_isLoading)
              const CircularProgressIndicator()
            else
              CustomButton(
                isPrimary: true,
                onPressed: _submitManualCode,
                text: 'Join Room',
              ),
          ],
        ),
      ),
    );
  }
}
