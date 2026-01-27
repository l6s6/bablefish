import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/view/bablefish_view.dart';
import 'package:open_wearable/apps/bablefish/view/share_room_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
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
      roomViewModel.leaveRoom(user);
      // Restore navigation stack by going to HomePage first
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (context) => const HomePage(),
        ),
      );
      // Then navigate to BablefishView
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (context) => const BablefishView(),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    print('Observer hinzugefügt');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    print('Observer entfernt');
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    print('Lifecycle State geändert: $state');

    if (state == AppLifecycleState.paused) {
      print('App ist geschlossen - lösche jetzt');
      _leaveRoom(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsViewModel = context.read<SettingsViewModel>();
    final roomViewModel = context.watch<RoomViewModel>();
    final user = settingsViewModel.user;
    final room = roomViewModel.currentRoom;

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
                    const Text('Waiting for a partner to join...',
                        style: TextStyle(fontSize: 18)),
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
                const Spacer(flex: 1),
                // Display connection information
                Text(
                  'You are connected with:',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  partnerUsername,
                  style: Theme.of(context)
                      .textTheme
                      .displaySmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                // Show partner's language if available
                if (partnerLanguage != null)
                  Text(
                    '(${partnerLanguage.name})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                const Spacer(flex: 2),
                // Placeholder for transcript display
                Text(
                  "Transcript",
                  style: const TextStyle(fontSize: 20),
                  textAlign: TextAlign.center,
                ),
                const Spacer(flex: 2),
                const SizedBox(height: 100),
              ],
            );
          },
        ),
      ),
    );
  }
}
