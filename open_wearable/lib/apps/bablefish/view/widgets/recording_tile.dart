import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:intl/intl.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
//import 'package:open_wearable/apps/bablefish/view/recording_view.dart';

/// This class represents a list item for a recording.
class RecordingTile extends StatelessWidget {
  final Recording _recording;
  final VoidCallback _onMorePressed;

  const RecordingTile({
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
        /*
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => RecordingPage(recording: _recording),
          ),
        );
        */
      },
    );
  }
}
