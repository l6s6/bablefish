import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:open_wearable/apps/bablefish/view/conversation_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/gesture_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/room_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/voice_command_view_model.dart';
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

  // Layout constants
  static const double _kPagePadding = 16.0;
  static const double _kScannerSize = 350.0;
  static const double _kScannerBorderWidth = 2.0;
  static const double _kScannerBorderRadiusOuter = 12.0;
  static const double _kScannerBorderRadiusInner = 10.0;
  static const double _kSpacerLarge = 40.0;
  static const double _kSpacerMedium = 20.0;
  static const double _kSpacerSmall = 12.0;
  static const double _kBottomSpacing = 50.0;
  static const double _kOrPaddingHorizontal = 5.0;
  static const double _kOrFontSize = 20.0;
  static const double _kManualLabelFontSize = 16.0;
  static const double _kTextFieldBorderRadius = 8.0;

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
      // Get all required ViewModels to pass to ConversationPage
      final settingsViewModel = context.read<SettingsViewModel>();
      final voiceCommandViewModel = context.read<VoiceCommandViewModel>();
      final gestureViewModel = context.read<GestureViewModel>();
      final conversationViewModel = context.read<ConversationViewModel>();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (context) => MultiProvider(
            providers: [
              ChangeNotifierProvider<RoomViewModel>.value(value: roomViewModel),
              ChangeNotifierProvider<SettingsViewModel>.value(
                value: settingsViewModel,
              ),
              ChangeNotifierProvider<VoiceCommandViewModel>.value(
                value: voiceCommandViewModel,
              ),
              ChangeNotifierProvider<GestureViewModel>.value(
                value: gestureViewModel,
              ),
              ChangeNotifierProvider<ConversationViewModel>.value(
                value: conversationViewModel,
              ),
            ],
            child: const ConversationPage(),
          ),
        ),
      );
    } else {
      // Show error message and allow re-scanning
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This Room does not exists or is already full.'),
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
        padding: const EdgeInsets.all(_kPagePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // QR code scanner window
            Container(
              height: _kScannerSize,
              width: _kScannerSize,
              decoration: BoxDecoration(
                border:
                    Border.all(color: Colors.blue, width: _kScannerBorderWidth),
                borderRadius: BorderRadius.circular(_kScannerBorderRadiusOuter),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_kScannerBorderRadiusInner),
                child: MobileScanner(
                  controller: _cameraController,
                  onDetect: _onCodeDetected,
                ),
              ),
            ),
            SizedBox(height: _kSpacerLarge),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _kOrPaddingHorizontal,
                  ),
                  child: Text(
                    'OR',
                    style: TextStyle(
                      fontSize: _kOrFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            SizedBox(height: _kSpacerMedium),
            // Manual entry section
            Text(
              'Input room code manually:',
              style: TextStyle(
                fontSize: _kManualLabelFontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: _kSpacerSmall),
            // Text field for manual code entry
            TextField(
              controller: _manualController,
              onSubmitted: (input) =>
                  _submitManualCode(), // Allow submission via keyboard enter
              decoration: InputDecoration(
                hintText: 'Enter code here',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(_kTextFieldBorderRadius),
                ),
                // Clear button to reset input
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: _manualController.clear,
                ),
              ),
            ),
            SizedBox(height: _kBottomSpacing),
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
