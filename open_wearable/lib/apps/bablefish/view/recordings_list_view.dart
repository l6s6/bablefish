import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_tile.dart';

/// This class represents the view for the list of recordings.
class RecordingsListPage extends StatefulWidget {
  const RecordingsListPage({super.key});

  @override
  State<RecordingsListPage> createState() => _RecordingsListPageState();
}

class _RecordingsListPageState extends State<RecordingsListPage> {
  // TODO Load from storage, not hard coded
  final List<Recording> _recordings = [
    Recording(
      title: "Talk with Jan",
      partnerName: "Jan",
      date: DateTime(2025, 12, 05, 12, 14),
      isFavourite: true,
      transcript: "This is a transcript",
      audioFilePath:
          "https://s3.amazonaws.com/scifri-episodes/scifri20181123-episode.mp3",
    ),
    Recording(
      title: "Talk with Lukas",
      partnerName: "Lukas",
      date: DateTime(2023, 12, 06, 13, 10),
      isFavourite: false,
      transcript: "This is a transcript",
      audioFilePath:
          "https://s3.amazonaws.com/scifri-episodes/scifri20181123-episode.mp3",
    ),
  ];

  @override
  Widget build(BuildContext context) {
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
          itemCount: _recordings.length,
          itemBuilder: (context, index) {
            return RecordingTile(recording: _recordings[index]);
          },
        ),
      ),
    );
  }
}
