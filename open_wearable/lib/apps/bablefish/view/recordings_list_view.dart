import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:intl/intl.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/recording_view.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_edit_dialog.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recordings/recording_view_model.dart';
import 'package:provider/provider.dart';

/// This class represents the view for the list of recordings.
class RecordingsListPage extends StatelessWidget {
  const RecordingsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final recordingsViewModel = context.watch<RecordingViewModel>();

    // Create a mutable copy of the recordings to sort them.
    final sortedRecordings =
        List<Recording>.from(recordingsViewModel.recordings);

    // Sort the list:
    // 1. Favorites are moved to the top.
    // 2. Within groups, items are sorted by date, with the newest first.
    sortedRecordings.sort((a, b) {
      if (a.isFavourite && !b.isFavourite) {
        return -1; // a (favourite) comes before b (not favourite)
      }
      if (!a.isFavourite && b.isFavourite) {
        return 1; // b (favourite) comes before a (not favourite)
      }
      // If both are favourites or both are not, sort by date descending.
      return b.endTime.compareTo(a.endTime);
    });

    sortedRecordings.add(
      Recording(
        title: 'Example Recording',
        partnerName: 'partnerName',
        startTime: DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
          DateTime.now().hour,
          DateTime.now().minute - 2,
        ),
        endTime: DateTime.now(),
        isFavourite: true,
        transcript: 'transcript',
        audioFilePath: 'audioFilePath',
        id: 'example-id',
      ),
    );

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
                  builder: (context) => const SettingsPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(5, 10, 0, 10),
        child: ListView.builder(
          itemCount: sortedRecordings.length,
          itemBuilder: (context, index) {
            final recording = sortedRecordings[index];
            return _RecordingTile(
              recording: recording,
              onMorePressed: () => showRecordingOptions(context, recording),
            );
          },
        ),
      ),
    );
  }
}

/// This class represents a list item for a recording.
class _RecordingTile extends StatelessWidget {
  final Recording _recording;
  final VoidCallback _onMorePressed;

  const _RecordingTile({
    super.key,
    required Recording recording,
    required VoidCallback onMorePressed,
  })  : _recording = recording,
        _onMorePressed = onMorePressed;

  @override
  Widget build(BuildContext context) {
    return PlatformListTile(
      title: Text(_recording.title),
      subtitle: Text(
        DateFormat("MMM dd, yyyy HH:mm").format(_recording.endTime),
        style: TextStyle(color: Colors.grey[600]),
      ),
      leading: const Icon(Icons.mic),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_recording.isFavourite) const Icon(Icons.star),
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: _onMorePressed,
          ),
        ],
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => RecordingPage(recording: _recording),
          ),
        );
      },
    );
  }
}
