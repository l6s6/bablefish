import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:open_wearable/apps/bablefish/view/conversation_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/view_model/room_view_model.dart';
import 'package:open_wearable/apps/bablefish/view_model/settings_view_model.dart';
import 'package:provider/provider.dart';

/// This class represents the view when a user wants to join a room.
class JoinRoomPage extends StatefulWidget {
  const JoinRoomPage({super.key});

  @override
  State<JoinRoomPage> createState() => _JoinRoomPageState();
}

class _JoinRoomPageState extends State<JoinRoomPage> {
  final TextEditingController _manualController = TextEditingController();
  final MobileScannerController _cameraController = MobileScannerController();
  bool _isScanning = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _manualController.dispose();
    _cameraController.dispose();
    super.dispose();
  }

  /// Handles the successful scan of a qr-code.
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

  /// Joins a room with the given room code.
  void _joinRoom(String roomCode) async {
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final userSettings = settingsViewModel.userSettings;

    _isLoading = true;

    final success = await roomViewModel.joinRoom(
      roomCode,
      userSettings,
    );

    _isLoading = false;

    if (!mounted) return;

    if (success) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (context) => ConversationPage(),
        ),
        (Route<dynamic> route) => false,
      );
    }
  }

  /// Submits the manual code entered by the user.
  void _submitManualCode() {
    final code = _manualController.text.trim();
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
            // Scanner-Fenster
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
            const Text(
              'Input room code manually:',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _manualController,
              onSubmitted: _joinRoom, // Allow submitting from keyboard
              decoration: InputDecoration(
                hintText: 'Enter code here',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: _manualController.clear,
                ),
              ),
            ),
            const SizedBox(height: 50),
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
