import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';

/// This class represents the bablefish apps start view where the user can create or join a room.
class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  /*
  TODO
  void _createRoom() async {
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final userSettings = settingsViewModel.userSettings;
    final String sessionID = "hostID"; //TODO

    final success = await roomViewModel.createRoom(userSettings, sessionID);

    if (!mounted) return;

    if (success) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(
          builder: (context) => ConversationPage(),
        ),
        (Route<dynamic> route) => false,
      );
    } else {
      // TODO handle RoomCode already inUse
    }
  }

   */

  @override
  Widget build(BuildContext context) {
    bool isLoading = false;
    // bool isLoading = context.watch<RoomViewModel>().isLoading; TODO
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
                      const Text(
                        'Welcome to\nBablefish',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 50, fontWeight: FontWeight.w900),
                      ),
                      const Spacer(
                        flex: 2,
                      ),
                      if (isLoading)
                        const CircularProgressIndicator()
                      else
                        CustomButton(
                          isPrimary: true,
                          onPressed: () => {}, //_createRoom,
                          text: 'Create Room',
                        ),
                      const SizedBox(height: 30),
                      CustomButton(
                        isPrimary: false,
                        onPressed: () {
                          /*
                          //TODO: create Session
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (context) => JoinRoomPage(),
                            ),
                          );

                           */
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
