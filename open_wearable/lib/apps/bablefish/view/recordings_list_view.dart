import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_tile.dart';
import 'package:open_wearable/apps/bablefish/view_model/recording_view_model.dart';
import 'package:provider/provider.dart';

/// This class represents the view for the list of recordings.
class RecordingsListPage extends StatefulWidget {
  const RecordingsListPage({super.key});

  @override
  State<RecordingsListPage> createState() => _RecordingsListPageState();
}

class _RecordingsListPageState extends State<RecordingsListPage> {
  @override
  Widget build(BuildContext context) {
    final recordingsViewModel = context.watch<RecordingViewModel>();
    List<Recording> recordings = recordingsViewModel.recordings;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recordings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => SettingsPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: EdgeInsets.fromLTRB(5, 10, 0, 10),
        child: ListView.builder(
          itemCount: recordings.length,
          itemBuilder: (context, index) {
            return RecordingTile(
              recording: recordings[recordings.length - index - 1],
            );
          },
        ),
      ),
    );
  }
}
