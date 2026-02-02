import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_edit_dialog.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recordings/recording_view_model.dart';
import 'package:provider/provider.dart';

/// Detail view for playing and managing a single recording.
///
/// Provides audio playback controls including:
/// - Play/Pause functionality
/// - Seek forward/backward by 10 seconds
/// - Timeline slider for seeking to specific positions
/// - Real-time position and duration display
///
/// Also displays recording metadata (title, date/time) and provides
/// access to recording options (rename, favorite, export, delete).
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

    // Listen to player state changes (playing/paused)
    _audioPlayer.playerStateStream.listen((playerState) {
      if (mounted) {
        setState(() {
          _isPlaying = playerState.playing;
        });
      }
    });

    // Listen to position updates for progress tracking
    _audioPlayer.positionStream.listen((position) {
      if (mounted) {
        setState(() {
          _currentPosition = position;
        });
      }
    });

    // Listen to duration changes (set when audio file is loaded)
    _audioPlayer.durationStream.listen((duration) {
      if (mounted) {
        setState(() {
          _totalDuration = duration ?? Duration.zero;
        });
      }
    });
  }

  /// Loads the audio file from the recording's file path.
  Future<void> _setInitialAudio() async {
    if (widget.recording.audioFilePath.isNotEmpty) {
      try {
        await _audioPlayer.setFilePath(widget.recording.audioFilePath);
      } catch (e) {
        debugPrint("⚠️ Could not load audio file: $e");
      }
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  /// Seeks backward by 10 seconds, stopping at the beginning if necessary.
  void _seekBackward() {
    final newPosition = _currentPosition - const Duration(seconds: 10);
    _audioPlayer
        .seek(newPosition > Duration.zero ? newPosition : Duration.zero);
  }

  /// Seeks forward by 10 seconds, stopping at the end if necessary.
  void _seekForward() {
    final newPosition = _currentPosition + const Duration(seconds: 10);
    _audioPlayer
        .seek(newPosition < _totalDuration ? newPosition : _totalDuration);
  }

  /// Builds the formatted transcript content with proper styling for different message types.
  Widget _buildTranscriptContent(String transcript) {
    // Split transcript into individual messages
    final lines = transcript.split('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: lines.map((line) {
        if (line.trim().isEmpty) return const SizedBox.shrink();

        // Add emojis only for display, not in stored transcript
        String displayLine;
        if (line.contains('You:')) {
          displayLine = line.replaceFirst('You:', '🎤 You:');
        } else if (line.contains('Partner:')) {
          displayLine = line.replaceFirst('Partner:', '🌐 Partner:');
        } else {
          displayLine = line;
        }

        // Determine message type and styling
        Color bgColor;
        Color textColor;
        IconData? icon;

        if (line.contains('You:')) {
          bgColor = Colors.blue.shade50;
          textColor = Colors.blue.shade900;
          icon = Icons.mic;
        } else if (line.contains('Partner:')) {
          bgColor = Colors.purple.shade50;
          textColor = Colors.purple.shade900;
          icon = Icons.translate;
        } else {
          bgColor = Colors.grey.shade50;
          textColor = Colors.grey.shade900;
          icon = Icons.text_fields;
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: bgColor.withValues(alpha: 0.5)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 16, color: textColor.withValues(alpha: 0.7)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  displayLine,
                  style: TextStyle(
                    fontSize: 13,
                    color: textColor,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watch for updates to the recording (e.g., title changes, favorite status)
    final Recording currentRecording = context
        .watch<RecordingViewModel>()
        .recordings
        .firstWhere((r) => r.id == widget.recording.id,
            orElse: () => widget.recording);

    // Format durations for display (HH:MM:SS)
    String currentTimeFormatted =
        _currentPosition.toString().split('.').first.padLeft(8, '0');
    String durationFormatted =
        _totalDuration.toString().split('.').first.padLeft(8, '0');

    return Scaffold(
      appBar: AppBar(
        title: Text(currentRecording.title),
        actions: [
          // More options button (rename, favorite, export, delete)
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
            // Display recording date and time range
            Text(
              "${DateFormat("MMM dd, yyyy HH:mm").format(currentRecording.startTime)} - ${DateFormat("HH:mm").format(currentRecording.endTime)}",
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 16),

            // Transcript section
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Transcript header
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          Icon(Icons.article,
                              size: 20, color: Colors.grey[700]),
                          const SizedBox(width: 8),
                          Text(
                            'Transcript',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[800],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: Colors.grey[300]),

                    // Transcript content
                    Expanded(
                      child: currentRecording.transcript.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.speaker_notes_off,
                                      size: 48,
                                      color: Colors.grey[400],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No transcript available',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : SingleChildScrollView(
                              padding: const EdgeInsets.all(12.0),
                              child: _buildTranscriptContent(
                                  currentRecording.transcript),
                            ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Audio controls section (only if audio file exists)
            if (currentRecording.audioFilePath.isNotEmpty) ...[
              // Timeline slider for seeking through the recording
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
              // Display current position and total duration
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
              // Playback control buttons: backward, play/pause, forward
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Skip backward 10 seconds button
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
                  // Play/Pause button (larger, primary action)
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
                        child:
                            Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                      ),
                    ),
                  ),
                  // Skip forward 10 seconds button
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
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
