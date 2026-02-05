import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/view/recording_edit_dialog.dart';
import 'package:open_wearable/apps/bablefish/view_model/recording_view_model.dart';
import 'package:provider/provider.dart';

/// This class represents the view for a recording.
class RecordingPage extends StatefulWidget {
  final Recording recording;
  const RecordingPage({super.key, required this.recording});

  @override
  State<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage> {
  late final AudioPlayer _audioPlayer;
  bool _isPlaying = false;
  Duration _currentPosition = Duration.zero;
  Duration _totalDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _setInitialAudio();

    _audioPlayer.playerStateStream.listen((playerState) {
      if (mounted) {
        setState(() {
          _isPlaying = playerState.playing;
        });
      }
    });

    _audioPlayer.positionStream.listen((position) {
      if (mounted) {
        setState(() {
          _currentPosition = position;
        });
      }
    });

    _audioPlayer.durationStream.listen((duration) {
      if (mounted) {
        setState(() {
          _totalDuration = duration ?? Duration.zero;
        });
      }
    });
  }

  Future<void> _setInitialAudio() async {
    await _audioPlayer.setFilePath(widget.recording.audioFilePath);
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  void _seekBackward() {
    final newPosition = _currentPosition - const Duration(seconds: 10);
    _audioPlayer
        .seek(newPosition > Duration.zero ? newPosition : Duration.zero);
  }

  void _seekForward() {
    final newPosition = _currentPosition + const Duration(seconds: 10);
    _audioPlayer
        .seek(newPosition < _totalDuration ? newPosition : _totalDuration);
  }

  @override
  Widget build(BuildContext context) {
    final Recording currentRecording =
        context.watch<RecordingViewModel>().recordings.firstWhere(
              (r) => r.id == widget.recording.id,
              orElse: () => widget.recording,
            );

    String currentTimeFormatted =
        _currentPosition.toString().split('.').first.padLeft(8, '0');
    String durationFormatted =
        _totalDuration.toString().split('.').first.padLeft(8, '0');

    return Scaffold(
      appBar: AppBar(
        title: Text(currentRecording.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () => showRecordingOptions(context, currentRecording),
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            Text(
              "${DateFormat("MMM dd, yyyy HH:mm").format(currentRecording.startTime)} - ${DateFormat("HH:mm").format(currentRecording.endTime)}",
              style: TextStyle(color: Colors.grey[600]),
            ),
            const Spacer(flex: 1),
            Slider(
              min: 0,
              max: _totalDuration.inSeconds.toDouble() > 0
                  ? _totalDuration.inSeconds.toDouble()
                  : 1.0,
              label: currentTimeFormatted,
              value: _currentPosition.inSeconds.toDouble(),
              onChanged: (value) {
                _audioPlayer.seek(Duration(seconds: value.round()));
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    currentTimeFormatted,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  Text(
                    durationFormatted,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                SizedBox(
                  width: 70,
                  height: 70,
                  child: FittedBox(
                    child: FloatingActionButton(
                      heroTag: 'backwards_button',
                      backgroundColor: Colors.grey[200],
                      foregroundColor: Colors.grey[800],
                      elevation: 0,
                      onPressed: _seekBackward,
                      child: const Icon(Icons.replay_10),
                    ),
                  ),
                ),
                SizedBox(
                  width: 100,
                  height: 100,
                  child: FittedBox(
                    child: FloatingActionButton(
                      heroTag: 'play_button',
                      backgroundColor: Colors.grey[800],
                      foregroundColor: Colors.white,
                      elevation: 0,
                      onPressed: () => {
                        if (_isPlaying)
                          _audioPlayer.pause()
                        else
                          _audioPlayer.play(),
                      },
                      child: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                    ),
                  ),
                ),
                SizedBox(
                  width: 70,
                  height: 70,
                  child: FittedBox(
                    child: FloatingActionButton(
                      heroTag: 'forwards_button',
                      backgroundColor: Colors.grey[200],
                      foregroundColor: Colors.grey[800],
                      elevation: 0,
                      onPressed: _seekForward,
                      child: const Icon(Icons.forward_10),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }
}
