import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/view/conversation_view.dart';
import 'package:open_wearable/apps/bablefish/view/join_room_view.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';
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
  static const double _kMediumGap = 24.0;

  static const double _kInfoTabTitleFontSize = 18.0;
  static const double _kInfoTabBodyFontSize = 14.0;

  // Title styling constants
  static const double _kTitleFontSize = 50.0;
  static const FontWeight _kTitleFontWeight = FontWeight.w900;

  // Spacer flex constants
  static const int _kSpacerFlexTop = 1;
  static const int _kSpacerFlexMiddle = 2;

  bool _hasCheckedToken = false;

  @override
  void initState() {
    super.initState();

    // Setup gesture callback for earable single-click to start voice command
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gestureViewModel = context.read<GestureViewModel>();
      final voiceCommandViewModel = context.read<VoiceCommandViewModel>();

      // Setup voice command callbacks for room operations
      voiceCommandViewModel.setRoomOperationCallbacks(
        createRoom: _createRoom,
        joinRoom: _joinRoomWithCode,
      );

      gestureViewModel.setupGestureCallbacks(
        onVoiceCommandTrigger: () async {
          debugPrint('🎤 SessionsPage: Starting voice command via gesture');
          await voiceCommandViewModel.startListening();
        },
        onLeaveRoom: () async {
          // Not applicable in SessionsPage since user is not in a room
          debugPrint(
            '🚪 SessionsPage: Leave room gesture ignored (not in room)',
          );
        },
        isInRoom: () => false, // Always false when in SessionsPage
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Check token expiry only once after the widget tree is built
    if (!_hasCheckedToken) {
      _hasCheckedToken = true;
      if (_isTokenExpired()) {
        _showTokenExpiredWarning();
      }
    }
  }

  void _showTokenExpiredWarning() {
    // Use addPostFrameCallback to ensure the scaffold is ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('LT Token is expired. Please update in Settings.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    });
  }

  /// Creates a new conversation room with the current user as host.
  ///
  /// On success, navigates to ConversationPage using pushAndRemoveUntil
  /// to prevent users from accidentally leaving the room via back button.
  void _createRoom() async {
    if (_isTokenExpired()) {
      _showTokenExpiredWarning();
    }
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final user = settingsViewModel.user;

    final success = await roomViewModel.createRoom(user);

    if (!mounted) return;

    if (success) {
      debugPrint(
        'SessionsPage: Room created successfully, navigating to conversation',
      );

      // Get all the required ViewModels to pass them to ConversationPage
      final roomViewModel = context.read<RoomViewModel>();

      // Clear navigation stack to prevent accidental room exit and navigate to ConversationPage
      _navigateToConversationPage(roomViewModel);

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

  bool _isTokenExpired() {
    final settingsViewModel = context.read<SettingsViewModel>();
    String? token = settingsViewModel.user.ltToken;

    if (token == null) {
      // return false to avoid showing error message
      return false;
    }
    try {
      // Split by Pipeline
      final parts = token.split('|');

      if (parts.length < 2) {
        // return false to avoid showing error message
        return false;
      }

      // Timestamp is second element
      final timestampStr = parts[1];
      final timestamp = int.parse(timestampStr);

      // Convert to DateTime
      final expiryDate = DateTime.fromMillisecondsSinceEpoch(
        timestamp * 1000,
        isUtc: true,
      );

      // Compare to now
      final now = DateTime.now().toUtc();

      return now.isAfter(expiryDate);
    } catch (e) {
      print('Error parsing token: $e');
      return false; // Bei Fehler als abgelaufen behandeln
    }
  }

  void _navigateToConversationPage(RoomViewModel roomViewModel) {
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
  }

  /// Joins a room with the specified room code from voice command
  void _joinRoomWithCode(String roomCode) async {
    if (_isTokenExpired()) {
      _showTokenExpiredWarning();
    }

    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final user = settingsViewModel.user;

    debugPrint('SessionsPage: Joining room via voice command: $roomCode');
    final success = await roomViewModel.joinRoom(roomCode, user);

    if (!mounted) return;

    if (success) {
      debugPrint(
        'SessionsPage: Room joined successfully, navigating to conversation',
      );
      _navigateToConversationPage(context.read<RoomViewModel>());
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

  /// Shows a comprehensive tutorial dialog explaining app features and usage.
  void _showTutorialDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.school),
              const Text('App Tutorial'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Settings Section
                _buildTutorialSection(
                  icon: Icons.settings,
                  title: 'Settings',
                  content: [
                    '• Username: Your display name in conversations',
                    '• Language: Your preferred conversation language',
                    '• LT Token: Authentication token for translation service',
                    '• Audio Volume: TTS (Text-to-Speech) output volume (0-100)',
                  ],
                ),
                const SizedBox(height: _kMediumGap),

                // Voice Commands Section
                _buildTutorialSection(
                  icon: Icons.mic,
                  title: 'Voice Commands',
                  content: [
                    '• Single click earable button to activate voice commands',
                    '• Wait for the activation sound before speaking',
                    '• Say "Create Room" to start a new conversation',
                    '• Say "Join Room" to enter an existing room',
                    '• After "Join Room", wait for second tone and say the room code',
                  ],
                ),
                const SizedBox(height: _kMediumGap),

                // Session Controls Section
                _buildTutorialSection(
                  icon: Icons.headset,
                  title: 'Session Controls',
                  content: [
                    '• Double-click earable button to leave current room',
                    '• Works only when you\'re in an active conversation',
                    '• Single-click activates voice commands when not in session',
                  ],
                ),
                const SizedBox(height: _kMediumGap),

                // Room Codes Section
                _buildTutorialSection(
                  icon: Icons.location_city,
                  title: 'Room Codes',
                  content: [
                    '• European cities: Amsterdam, Berlin, London, Paris, ...',
                    '• American cities: New York, Toronto, Washington...',
                    '• Other cities: Cairo, Sydney...',
                  ],
                ),
                const SizedBox(height: _kMediumGap),

                // Quick Start Section
                _buildTutorialSection(
                  icon: Icons.play_arrow,
                  title: 'Quick Start Guide',
                  content: [
                    '1. Set up your username and language in settings',
                    '2. Single-click earable → say "Create Room"',
                    '3. Share room code with partner',
                    '4. Partner: Single-click → "Join Room" → say code',
                    '5. Start conversation with real-time translation!',
                    '6. Double-click earable to leave when done',
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Got it!',
                style: TextStyle(color: Colors.black),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Helper method to build consistent tutorial sections.
  Widget _buildTutorialSection({
    required IconData icon,
    required String title,
    required List<String> content,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: _kInfoTabTitleFontSize),
            Text(
              title,
              style: const TextStyle(
                fontSize: _kInfoTabTitleFontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        ...content.map(
          (item) => Padding(
            padding: const EdgeInsets.only(left: _kMediumGap),
            child: Text(
              item,
              style: const TextStyle(fontSize: _kInfoTabBodyFontSize),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isLoading = context.watch<RoomViewModel>().isLoading;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bablefish'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info),
            onPressed: _showTutorialDialog,
          ),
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
                minWidth: constraints.maxWidth,
              ),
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
                          final conversationViewModel =
                              context.read<ConversationViewModel>();

                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (context) => MultiProvider(
                                providers: [
                                  ChangeNotifierProvider<RoomViewModel>.value(
                                    value: roomViewModel,
                                  ),
                                  ChangeNotifierProvider<
                                      SettingsViewModel>.value(
                                    value: settingsViewModel,
                                  ),
                                  ChangeNotifierProvider<
                                      VoiceCommandViewModel>.value(
                                    value: voiceCommandViewModel,
                                  ),
                                  ChangeNotifierProvider<
                                      GestureViewModel>.value(
                                    value: gestureViewModel,
                                  ),
                                  ChangeNotifierProvider<
                                      ConversationViewModel>.value(
                                    value: conversationViewModel,
                                  ),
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
