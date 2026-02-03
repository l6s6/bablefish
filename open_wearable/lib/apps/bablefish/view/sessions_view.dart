import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/view/conversation_view.dart';
import 'package:open_wearable/apps/bablefish/view/join_room_view.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/interaction/gesture_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/interaction/voice_command_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/preferences/settings_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/session/room_view_model.dart';
import 'package:provider/provider.dart';

/// Landing page for the Bablefish app sessions feature.
///
/// Provides two main actions:
/// - Create Room: Starts a new conversation room as host
/// - Join Room: Allows joining an existing room via code/QR
///
/// Upon successful room creation, navigates to ConversationPage
/// and clears navigation stack to prevent accidental exits.
class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {

  @override
  void initState() {
    super.initState();

    // Setup gesture callback for earable single-click to start voice command
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gestureViewModel = context.read<GestureViewModel>();
      final voiceCommandViewModel = context.read<VoiceCommandViewModel>();

      gestureViewModel.setupGestureCallbacks(
        onVoiceCommandTrigger: () {
          debugPrint('🎤 SessionsPage: Starting voice command via gesture');
          voiceCommandViewModel.startListening();
        },
        onLeaveRoom: () async {
          // Not applicable in SessionsPage since user is not in a room
          debugPrint('🚪 SessionsPage: Leave room gesture ignored (not in room)');
        },
        isInRoom: () => false, // Always false when in SessionsPage
      );
    });
  }

  /// Creates a new conversation room with the current user as host.
  ///
  /// On success, navigates to ConversationPage using pushAndRemoveUntil
  /// to prevent users from accidentally leaving the room via back button.
  void _createRoom() async {
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final user = settingsViewModel.user;

    final success = await roomViewModel.createRoom(user);

    if (!mounted) return;

    if (success) {
      // Clear navigation stack to prevent accidental room exit
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (context) => ConversationPage(),
        ),
            (Route<dynamic> route) => false,
      );
    } else {
      // TODO: Handle case where room code is already in use
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isLoading = context.watch<RoomViewModel>().isLoading;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bablefish'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => const SettingsPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                  minWidth: constraints.maxWidth),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Spacer(flex: 1),
                      // App title/welcome message
                      const Text(
                        'Welcome to\nBablefish',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 50, fontWeight: FontWeight.w900),
                      ),
                      const Spacer(flex: 2),
                      // Show loading indicator during room creation
                      if (isLoading)
                        const CircularProgressIndicator()
                      else
                        CustomButton(
                          isPrimary: true,
                          onPressed: _createRoom,
                          text: 'Create Room',
                        ),
                      const SizedBox(height: 30),
                      // Navigate to join room page
                      CustomButton(
                        isPrimary: false,
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (context) => JoinRoomPage(),
                            ),
                          );
                        },
                        text: 'Join Room',
                      ),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}