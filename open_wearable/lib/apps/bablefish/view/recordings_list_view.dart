import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:intl/intl.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/recording_view.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_edit_dialog.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';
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

  // Layout constants
  static const double _kListPaddingTop = 10.0;
  static const double _kListPaddingBottom = 10.0;
  static const double _kListPaddingLeft = 0.0;
  static const double _kListPaddingRight = 0.0;

  // Sort comparison constants
  static const int _kSortBefore = -1;
  static const int _kSortAfter = 1;

  @override
  Widget build(BuildContext context) {
    // Use watch instead of read so UI rebuilds when recordings change
    final recordingsViewModel = context.watch<RecordingViewModel>();

    // Create a mutable copy of the recordings to sort them
    final sortedRecordings =
        List<Recording>.from(recordingsViewModel.recordings);

    // Sort the list:
    // 1. Favorites are moved to the top
    // 2. Within groups, items are sorted by date, with the newest first
    sortedRecordings.sort((a, b) {
      if (a.isFavourite && !b.isFavourite) {
        return _kSortBefore; // a (favourite) comes before b (not favourite)
      }
      if (!a.isFavourite && b.isFavourite) {
        return _kSortAfter; // b (favourite) comes before a (not favourite)
      }
      // If both are favourites or both are not, sort by date descending
      return b.endTime.compareTo(a.endTime);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recordings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              // Get the current providers to pass them to the settings page
              final settingsViewModel = context.read<SettingsViewModel>();

              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) =>
                      ChangeNotifierProvider<SettingsViewModel>.value(
                    value: settingsViewModel,
                    child: const SettingsPage(),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(
          _kListPaddingLeft,
          _kListPaddingTop,
          _kListPaddingRight,
          _kListPaddingBottom,
        ),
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

  // Layout constants
  static const double _kTilePaddingLeft = 15.0;

  // Color shade constant
  static const int _kSubtitleColorShade = 600;

  const _RecordingTile({
    required Recording recording,
    required VoidCallback onMorePressed,
  })  : _recording = recording,
        _onMorePressed = onMorePressed;

  @override
  Widget build(BuildContext context) {
    return PlatformListTile(
      material: (context, platform) => MaterialListTileData(
        contentPadding: const EdgeInsets.only(left: _kTilePaddingLeft),
      ),
      title: Text(_recording.title),
      subtitle: Text(
        DateFormat("MMM dd, yyyy HH:mm").format(_recording.endTime),
        style: TextStyle(color: Colors.grey[_kSubtitleColorShade]),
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
        // Get the RecordingViewModel to pass it to the RecordingPage
        final recordingViewModel = context.read<RecordingViewModel>();

        Navigator.push(
          context,
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'RecordingPage'),
            builder: (context) =>
                ChangeNotifierProvider<RecordingViewModel>.value(
              value: recordingViewModel,
              child: RecordingPage(recording: _recording),
            ),
          ),
        );
      },
    );
  }
}
