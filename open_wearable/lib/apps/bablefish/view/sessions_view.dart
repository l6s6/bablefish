import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/view/conversation_view.dart';
import 'package:open_wearable/apps/bablefish/view/join_room_view.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/gesture_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/room_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/voice_command_view_model.dart';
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
  // Layout constants
  static const double _kPagePadding = 16.0;
  static const double _kButtonSpacing = 30.0;
  static const double _kBottomSpacing = 100.0;

  // Title styling constants
  static const double _kTitleFontSize = 50.0;
  static const FontWeight _kTitleFontWeight = FontWeight.w900;

  // Spacer flex constants
  static const int _kSpacerFlexTop = 1;
  static const int _kSpacerFlexMiddle = 2;

  @override
  void initState() {
    super.initState();

    // Setup gesture callback for earable single-click to start voice command
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gestureViewModel = context.read<GestureViewModel>();
      final voiceCommandViewModel = context.read<VoiceCommandViewModel>();

      // Setup voice command callbacks for room operations
      voiceCommandViewModel.setRoomOperationCallbacks(
        createRoom: () => _createRoom(),
        joinRoom: (roomCode) => _joinRoomWithCode(roomCode),
      );

      gestureViewModel.setupGestureCallbacks(
        onVoiceCommandTrigger: () async {
          debugPrint('🎤 SessionsPage: Starting voice command via gesture');
          await voiceCommandViewModel.startListening();
        },
        onLeaveRoom: () async {
          // Not applicable in SessionsPage since user is not in a room
          debugPrint(
              '🚪 SessionsPage: Leave room gesture ignored (not in room)');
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

    debugPrint('SessionsPage: Creating room via voice command');
    final success = await roomViewModel.createRoom(user);

    if (!mounted) return;

    if (success) {
      debugPrint(
          'SessionsPage: Room created successfully, navigating to conversation');

      // Get all the required ViewModels to pass them to ConversationPage
      final roomViewModel = context.read<RoomViewModel>();
      final settingsViewModel = context.read<SettingsViewModel>();
      final voiceCommandViewModel = context.read<VoiceCommandViewModel>();
      final gestureViewModel = context.read<GestureViewModel>();

      // Clear navigation stack to prevent accidental room exit and navigate to ConversationPage
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (context) => MultiProvider(
            providers: [
              ChangeNotifierProvider<RoomViewModel>.value(value: roomViewModel),
              ChangeNotifierProvider<SettingsViewModel>.value(
                  value: settingsViewModel),
              ChangeNotifierProvider<VoiceCommandViewModel>.value(
                  value: voiceCommandViewModel),
              ChangeNotifierProvider<GestureViewModel>.value(
                  value: gestureViewModel),
            ],
            child: const ConversationPage(),
          ),
        ),
        (Route<dynamic> route) => false,
      );

      // Push to ShareRoomPage after room creation
      final room = roomViewModel.currentRoom;
      if (room == null) {
        debugPrint('SessionsPage: Failed to create room');
        // Show error message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to create room. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  /// Joins a room with the specified room code from voice command
  void _joinRoomWithCode(String roomCode) async {
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final user = settingsViewModel.user;

    debugPrint('SessionsPage: Joining room via voice command: $roomCode');
    final success = await roomViewModel.joinRoom(roomCode, user);

    if (!mounted) return;

    if (success) {
      debugPrint(
          'SessionsPage: Room joined successfully, navigating to conversation');

      // Get all the required ViewModels to pass them to ConversationPage
      final settingsViewModel = context.read<SettingsViewModel>();
      final voiceCommandViewModel = context.read<VoiceCommandViewModel>();
      final gestureViewModel = context.read<GestureViewModel>();

      // Clear navigation stack and navigate to conversation
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (context) => MultiProvider(
            providers: [
              ChangeNotifierProvider<RoomViewModel>.value(value: roomViewModel),
              ChangeNotifierProvider<SettingsViewModel>.value(
                  value: settingsViewModel),
              ChangeNotifierProvider<VoiceCommandViewModel>.value(
                  value: voiceCommandViewModel),
              ChangeNotifierProvider<GestureViewModel>.value(
                  value: gestureViewModel),
            ],
            child: const ConversationPage(),
          ),
        ),
        (Route<dynamic> route) => false,
      );
    } else {
      debugPrint('SessionsPage: Failed to join room: $roomCode');
      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Room "$roomCode" does not exist or is full.'),
            backgroundColor: Colors.red,
          ),
        );
      }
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
              // Get the current providers to pass them to the settings page
              final settingsViewModel = context.read<SettingsViewModel>();

              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) =>
                      ChangeNotifierProvider<SettingsViewModel>.value(
                    value: settingsViewModel,
                    child: const SettingsPage(),
                  ),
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
                  padding: const EdgeInsets.all(_kPagePadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Spacer(flex: _kSpacerFlexTop),
                      // App title/welcome message
                      const Text(
                        'Welcome to\nBablefish',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: _kTitleFontSize,
                          fontWeight: _kTitleFontWeight,
                        ),
                      ),
                      const Spacer(flex: _kSpacerFlexMiddle),
                      // Show loading indicator during room creation
                      if (isLoading)
                        const CircularProgressIndicator()
                      else
                        CustomButton(
                          isPrimary: true,
                          onPressed: _createRoom,
                          text: 'Create Room',
                        ),
                      const SizedBox(height: _kButtonSpacing),
                      // Navigate to join room page
                      CustomButton(
                        isPrimary: false,
                        onPressed: () {
                          // Get all required ViewModels to pass to JoinRoomPage
                          final roomViewModel = context.read<RoomViewModel>();
                          final settingsViewModel =
                              context.read<SettingsViewModel>();
                          final voiceCommandViewModel =
                              context.read<VoiceCommandViewModel>();
                          final gestureViewModel =
                              context.read<GestureViewModel>();

                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (context) => MultiProvider(
                                providers: [
                                  ChangeNotifierProvider<RoomViewModel>.value(
                                      value: roomViewModel),
                                  ChangeNotifierProvider<
                                          SettingsViewModel>.value(
                                      value: settingsViewModel),
                                  ChangeNotifierProvider<
                                          VoiceCommandViewModel>.value(
                                      value: voiceCommandViewModel),
                                  ChangeNotifierProvider<
                                          GestureViewModel>.value(
                                      value: gestureViewModel),
                                ],
                                child: const JoinRoomPage(),
                              ),
                            ),
                          );
                        },
                        text: 'Join Room',
                      ),
                      const SizedBox(height: _kBottomSpacing),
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
