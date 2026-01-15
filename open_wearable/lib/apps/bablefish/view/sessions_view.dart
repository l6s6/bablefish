import 'package:flutter/material.dart';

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
    // bool isLoading = context.watch<RoomViewModel>().isLoading; TODO
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bablefish'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              /*
              TODO
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => SettingsPage(),
                ),
              );

               */
            },
          ),
        ],
      ),
      body: Container(
        padding: const EdgeInsets.all(16.0),
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Spacer(flex: 1),
            const Text(
              'Welcome to\nBablefish',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 50, fontWeight: FontWeight.w900),
            ),
            Spacer(
              flex: 2,
            ),
            /*
            if (isLoading)
              const CircularProgressIndicator()
            else
              CustomButton(
                isPrimary: true,
                onPressed: _createRoom,
                text: 'Create Room',
              ),
            const SizedBox(height: 30),
            CustomButton(
              isPrimary: false,
              onPressed: () {
                //TODO: create Session
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (context) => JoinRoomPage(),
                  ),
                );
              },
              text: 'Join Room',
            ),
            TODO
             */
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }
}
