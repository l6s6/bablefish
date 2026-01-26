import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/recording_view.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_edit_dialog.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recordings/recording_view_model.dart';
import 'package:provider/provider.dart';

/// List view displaying all saved conversation recordings.
///
/// Recordings are sorted with favorites at the top, then by date (newest first).
/// Each recording tile shows:
/// - Title and end date/time
/// - Favorite indicator (star icon)
/// - More options button (rename, favorite, export, delete)
///
/// Tapping a recording opens the detail view for playback.
class RecordingsListPage extends StatelessWidget {
  const RecordingsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final recordingsViewModel = context.watch<RecordingViewModel>();

    // Create a mutable copy of the recordings to sort them
    final sortedRecordings =
        List<Recording>.from(recordingsViewModel.recordings);

    // Sort the list:
    // 1. Favorites are moved to the top
    // 2. Within groups, items are sorted by date, with the newest first
    sortedRecordings.sort((a, b) {
      if (a.isFavourite && !b.isFavourite) {
        return -1; // a (favourite) comes before b (not favourite)
      }
      if (!a.isFavourite && b.isFavourite) {
        return 1; // b (favourite) comes before a (not favourite)
      }
      // If both are favourites or both are not, sort by date descending
      return b.endTime.compareTo(a.endTime);
    });

    // Add example recordings for demonstration/testing
    sortedRecordings.add(
      Recording(
        title: 'Example Recording 1',
        partnerName: 'partnerName',
        startTime: DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
          DateTime.now().hour,
          DateTime.now().minute - 10,
        ),
        endTime: DateTime.now(),
        isFavourite: true,
        transcript: 'transcript',
        audioFilePath: 'audioFilePath',
        id: 'example-id',
      ),
    );

    sortedRecordings.add(
      Recording(
        title: 'Example Recording 2',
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
        id: 'example-id2',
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
        padding: const EdgeInsets.fromLTRB(15, 10, 0, 10),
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

/// Individual list item representing a single recording.
///
/// Displays recording metadata and navigation/action buttons.
/// Tapping the tile navigates to the recording detail/playback page.
class _RecordingTile extends StatelessWidget {
  final Recording _recording;
  final VoidCallback _onMorePressed;

  const _RecordingTile({
    required Recording recording,
    required VoidCallback onMorePressed,
  })  : _recording = recording,
        _onMorePressed = onMorePressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Navigate to recording detail page for playback
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => RecordingPage(recording: _recording),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Left side: icon and recording info
            Row(
              children: [
                const Icon(Icons.mic),
                SizedBox(width: 35),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _recording.title,
                      style: TextStyle(fontSize: 16),
                    ),
                    Text(
                      DateFormat("MMM dd, yyyy HH:mm")
                          .format(_recording.endTime),
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                ),
              ],
            ),
            // Right side: favorite indicator and more options button
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_recording.isFavourite) const Icon(Icons.star),
                IconButton(
                  icon: const Icon(Icons.more_vert),
                  onPressed: _onMorePressed,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
