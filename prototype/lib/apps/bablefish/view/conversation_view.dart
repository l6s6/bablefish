import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/view/bablefish_view.dart';
import 'package:open_wearable/apps/bablefish/view/share_room_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/view_model/room_view_model.dart';
import 'package:open_wearable/apps/bablefish/view_model/settings_view_model.dart';
import 'package:open_wearable/widgets/home_page.dart';
import 'package:provider/provider.dart';

/// This class represents the view when a user is in a room.
class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key});

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  void _leaveRoom() async {
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final userSettings = settingsViewModel.userSettings;

    final bool? confirmed = await showDialog<bool>(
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

    if (confirmed == true) {
      roomViewModel.leaveRoom(userSettings);
      // Push to APps page first to restore stack
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (context) => const HomePage(),
        ),
      );
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (context) => const BablefishView(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsViewModel = context.read<SettingsViewModel>();
    final roomViewModel = context.watch<RoomViewModel>();
    final user = settingsViewModel.userSettings;
    final room = roomViewModel.currentRoom;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Conversation'),
        actions: [
          IconButton(
            onPressed: () async {
              _leaveRoom();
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
            // State 1: The room data is loading or the room has been closed by the host.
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

            // State 2: The partner has left, and we are waiting for a new one to join.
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

            // State 3: Everything is connected and the conversation is active.
            final bool isHost = room.hostUserId == user.userId;
            final String partnerUsername =
                (isHost ? room.guestUsername : room.hostUsername) ?? 'Partner';
            final Languages? partnerLanguage =
                isHost ? room.guestLanguage : room.hostLanguage;

            return Column(
              children: [
                const Spacer(flex: 1),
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
                if (partnerLanguage != null)
                  Text(
                    '(${partnerLanguage.name})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                const Spacer(flex: 2),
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
