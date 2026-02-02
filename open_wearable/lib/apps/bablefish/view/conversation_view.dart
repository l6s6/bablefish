import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/bablefish_view.dart';
import 'package:open_wearable/apps/bablefish/view/share_room_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/interaction/gesture_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/preferences/settings_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/session/room_view_model.dart';
import 'package:open_wearable/widgets/home_page.dart';
import 'package:provider/provider.dart';

/// Main conversation view displayed when a user is in an active room.
///
/// Handles three primary states:
/// 1. Loading/Syncing: Room data is being loaded or the room was closed
/// 2. Waiting: Waiting for a conversation partner to join
/// 3. Active: Connected with a partner and ready for conversation
///
/// Provides functionality to leave the room with a confirmation dialog.
class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key});

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage>
    with WidgetsBindingObserver {
  // Track local volume state
  double? _currentVolume;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Setup gesture callback for earable double-click to leave room
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gestureViewModel = context.read<GestureViewModel>();
      gestureViewModel.setupGestureCallbacks(
        onVoiceCommandTrigger: () {
          // Voice commands not needed in conversation view
        },
        onLeaveRoom: () async {
          // Use existing _leaveRoom method without confirmation
          _leaveRoom(false);
        },
        isInRoom: () => true, // Always in room when in ConversationPage
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Handles the room leaving process with user confirmation.
  ///
  /// Shows a confirmation dialog before leaving. On confirmation:
  /// - Calls the view model to leave the room
  /// - Navigates back to HomePage and then to BablefishView
  void _leaveRoom(bool requiresConfirmation) async {
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final user = settingsViewModel.user;

    bool? confirmed = false;

    // Show confirmation dialog
    if (requiresConfirmation) {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Leave Room?'),
          content: const Text(
            'Do you want to leave this room? This action cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
    } else {
      confirmed = true;
    }

    if (confirmed == true) {
      if (roomViewModel.currentRoom != null) {
        roomViewModel.leaveRoom(user);
      }

      // Navigate back to HomePage, removing all routes
      await Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (context) => const HomePage(),
        ),
        (route) => false, // Remove all previous routes
      );
      print('Leaving room...$mounted');
      // Adding Delay if not mounted to prevent Rendering Stack Error
      while (!mounted) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      // Then navigate to BablefishView after a brief delay
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => const BablefishView(),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsViewModel = context.read<SettingsViewModel>();
    final roomViewModel = context.watch<RoomViewModel>();
    final user = settingsViewModel.user;
    final room = roomViewModel.currentRoom;

    // Initialize volume from user settings if not set
    _currentVolume ??= user.ttsVolume.toDouble();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Conversation'),
        actions: [
          // Leave room button (styled as call end)
          IconButton(
            onPressed: () async {
              _leaveRoom(true);
            },
            icon: const Icon(Icons.call_end),
          ),
        ],
      ),
      body: Container(
        padding: const EdgeInsets.all(16.0),
        width: double.infinity,
        child: Builder(
          builder: (context) {
            // State 1: Loading - Room data is being synced or room was closed by host
            if (room == null) {
              // Schedule navigation after build is complete
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _leaveRoom(false);
                }
              });
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Syncing room status...'),
                  ],
                ),
              );
            }

            // State 2: Waiting - Partner has left, waiting for someone to join
            if (room.status == RoomStatus.waiting) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(),
                    const Text(
                      'Waiting for a partner to join...',
                      style: TextStyle(fontSize: 18),
                    ),
                    const SizedBox(height: 24),
                    const CircularProgressIndicator(),
                    const Spacer(),
                    CustomButton(
                      isPrimary: false,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (context) =>
                                ShareRoomPage(roomCode: room.roomCode),
                          ),
                        );
                      },
                      text: 'Share',
                    ),
                    const SizedBox(height: 100),
                  ],
                ),
              );
            }

            // State 3: Active - Connected with partner, conversation is active
            // Determine if current user is the host or guest
            final bool isHost = room.host.userId == user.userId;
            // Get partner's username (guest if user is host, host if user is guest)
            final String partnerUsername =
                (isHost ? room.guest?.username : room.host.username) ??
                    'Partner';
            // Get partner's language preference
            final Languages? partnerLanguage =
                isHost ? room.guest?.language : room.host.language;

            return Column(
              children: [
                const SizedBox(height: 16),
                // Display connection information
                Text(
                  'Connected with:',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  partnerUsername,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                // Show partner's language if available
                if (partnerLanguage != null)
                  Text(
                    '(${partnerLanguage.name})',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                const SizedBox(height: 8),
                // Translation status
                if (roomViewModel.isTranslationActive)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.mic, size: 16, color: Colors.green),
                        const SizedBox(width: 4),
                        Text(
                          roomViewModel.translationStatus.displayName,
                          style: const TextStyle(color: Colors.green),
                        ),
                      ],
                    ),
                  ),

                // Partner speaking indicator
                if (roomViewModel.isPartnerSpeaking)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.orange.withValues(alpha: 0.5),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.orange,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$partnerUsername is speaking...',
                          style: const TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                const Divider(),
                // Transcript display
                Expanded(
                  child: roomViewModel.transcript.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.mic_none,
                                size: 64,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Start speaking...',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey[600],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Your conversation will appear here',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          reverse: false,
                          padding: const EdgeInsets.all(8.0),
                          itemCount: roomViewModel.transcript.length,
                          itemBuilder: (context, index) {
                            final message = roomViewModel.transcript[index];
                            final isOwnASR = message.contains('You:');
                            final isPartnerMT = message.contains('Partner:');

                            // Add emojis only for display, not in stored transcript
                            String displayMessage;
                            if (isOwnASR) {
                              displayMessage =
                                  message.replaceFirst('You:', '🎤 You:');
                            } else if (isPartnerMT) {
                              displayMessage = message.replaceFirst(
                                  'Partner:', '🌐 Partner:');
                            } else {
                              displayMessage = message;
                            }

                            // Determine color and icon
                            Color cardColor;
                            IconData iconData;
                            Color iconColor;

                            if (isOwnASR) {
                              cardColor = Colors.blue.shade50;
                              iconData = Icons.mic;
                              iconColor = Colors.blue;
                            } else if (isPartnerMT) {
                              cardColor = Colors.purple.shade50;
                              iconData = Icons.translate;
                              iconColor = Colors.purple;
                            } else {
                              cardColor = Colors.grey.shade50;
                              iconData = Icons.text_fields;
                              iconColor = Colors.grey;
                            }

                            return Card(
                              margin: const EdgeInsets.symmetric(
                                vertical: 4,
                                horizontal: 8,
                              ),
                              color: cardColor,
                              child: ListTile(
                                leading: Icon(
                                  iconData,
                                  color: iconColor,
                                ),
                                title: Text(
                                  displayMessage,
                                  style: const TextStyle(fontSize: 14),
                                ),
                                subtitle: Text(
                                  DateTime.now().toString().substring(11, 19),
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const Text(
                  'TTS Volume',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Row(
                  children: <Widget>[
                    IconButton(
                      icon: Icon(
                        _currentVolume! > 0
                            ? Icons.volume_up
                            : Icons.volume_off,
                        color: _currentVolume! > 0 ? Colors.blue : Colors.grey,
                      ),
                      onPressed: () {
                        setState(() {
                          if (_currentVolume! > 0) {
                            // Mute: save current volume and set to 0
                            _currentVolume = 0;
                          } else {
                            // Unmute: restore to saved volume or default 80
                            _currentVolume = user.ttsVolume.toDouble();
                            if (_currentVolume == 0) {
                              _currentVolume = 80;
                            }
                          }
                        });
                        // Update translator service immediately
                        roomViewModel.translatorService
                            .setTTSVolume(_currentVolume!.round());
                      },
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Slider(
                            value: _currentVolume!,
                            min: 0,
                            max: 100,
                            divisions: 100,
                            label: _currentVolume!.round().toString(),
                            onChanged: (double value) {
                              setState(() {
                                _currentVolume = value;
                              });
                              // Update the volume in the translator service immediately
                              roomViewModel.translatorService
                                  .setTTSVolume(value.round());
                            },
                            onChangeEnd: (double value) async {
                              // Save to user settings when the user finishes dragging
                              final newUser = User(
                                userId: user.userId,
                                username: user.username,
                                language: user.language,
                                ttsVolume: value.round(),
                              );
                              await settingsViewModel.updateSettings(newUser);
                            },
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        '${_currentVolume!.round()}%',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 50),
              ],
            );
          },
        ),
      ),
    );
  }
}
