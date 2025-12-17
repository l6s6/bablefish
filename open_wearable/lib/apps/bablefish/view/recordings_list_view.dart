import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/view/recording_edit_dialog.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_tile.dart';
import 'package:open_wearable/apps/bablefish/view_model/recording_view_model.dart';
import 'package:provider/provider.dart';

/// This class represents the view for the list of recordings.
class RecordingsListPage extends StatelessWidget {
  const RecordingsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Get the view model instance. `watch` ensures the UI rebuilds if recordings change.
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
            return RecordingTile(
              recording: recording,
              onMorePressed: () => showRecordingOptions(context, recording),
            );
          },
        ),
      ),
    );
  }
}
