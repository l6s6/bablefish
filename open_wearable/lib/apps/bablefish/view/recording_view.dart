import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_edit_dialog.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';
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
  final Recording _recording;
  const RecordingPage({super.key, required Recording recording})
      : _recording = recording;

  @override
  State<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage> {
  // Audio player and playback state
  late final AudioPlayer _audioPlayer;
  bool _isPlaying = false;
  Duration _currentPosition = Duration.zero;
  Duration _totalDuration = Duration.zero;

  // Layout / UI constants (remove magic numbers)
  static const double _kPagePadding = 16.0;
  static const double _kSmallGap = 8.0;
  static const double _kLargeGap = 16.0;
  static const double _kHeaderIconSize = 20.0;
  static const double _kHeaderTextSize = 16.0;
  static const double _kTranscriptIconSize = 16.0;
  static const double _kTranscriptFontSize = 13.0;
  static const double _kTranscriptPadding = 12.0;
  static const double _kTranscriptMarginBottom = 8.0;
  static const double _kTranscriptBorderRadius = 8.0;
  static const double _kTranscriptEmptyIconSize = 48.0;
  static const double _kTranscriptEmptyGap = 12.0;
  static const double _kSliderHorizontalPadding = 25.0;
  static const double _kSliderVerticalGap = 20.0;

  static const double _kBackButtonSize = 70.0;
  static const double _kPlayButtonSize = 100.0;
  static const double _kForwardButtonSize = 70.0;

  static const double _kSeekSeconds = 10.0;

  static const double _kSliderMin = 0.0;
  static const double _kSliderDefaultMax = 1.0;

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
    if (widget._recording.audioFilePath.isNotEmpty) {
      try {
        await _audioPlayer.setFilePath(widget._recording.audioFilePath);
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

  /// Seeks backward by [_kSeekSeconds] seconds, stopping at the beginning if necessary.
  void _seekBackward() {
    final newPosition =
        _currentPosition - Duration(seconds: _kSeekSeconds.round());
    _audioPlayer
        .seek(newPosition > Duration.zero ? newPosition : Duration.zero);
  }

  /// Seeks forward by [_kSeekSeconds] seconds, stopping at the end if necessary.
  void _seekForward() {
    final newPosition =
        _currentPosition + Duration(seconds: _kSeekSeconds.round());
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

        // Determine message type and styling
        Color bgColor;
        Color textColor;
        IconData? icon;
        String displayLine;

        // Add emojis for display and add colors for styling
        if (line.contains('You:')) {
          bgColor = Colors.blue.shade50;
          textColor = Colors.blue.shade900;
          icon = Icons.mic;
          displayLine = line.replaceFirst('You:', '🎤 You:');
        } else if (line.contains('Partner:')) {
          bgColor = Colors.purple.shade50;
          textColor = Colors.purple.shade900;
          icon = Icons.translate;
          displayLine = line.replaceFirst('Partner:', '🌐 Partner:');
        } else {
          bgColor = Colors.grey.shade50;
          textColor = Colors.grey.shade900;
          icon = Icons.text_fields;
          displayLine = line;
        }

        return Container(
          margin: const EdgeInsets.only(bottom: _kTranscriptMarginBottom),
          padding: const EdgeInsets.all(_kTranscriptPadding),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(_kTranscriptBorderRadius),
            border: Border.all(color: bgColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: _kTranscriptIconSize,
                color: textColor,
              ),
              const SizedBox(width: _kSmallGap),
              Expanded(
                child: Text(
                  displayLine,
                  style: TextStyle(
                    fontSize: _kTranscriptFontSize,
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
        .firstWhere((r) => r.id == widget._recording.id,
            orElse: () => widget._recording);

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
        padding: const EdgeInsets.all(_kPagePadding),
        child: Column(
          children: <Widget>[
            // Display recording date and time range
            Text(
              "${DateFormat("MMM dd, yyyy HH:mm").format(currentRecording.startTime)} - ${DateFormat("HH:mm").format(currentRecording.endTime)}",
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: _kLargeGap),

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
                      padding: const EdgeInsets.all(_kTranscriptPadding),
                      child: Row(
                        children: [
                          Icon(Icons.article,
                              size: _kHeaderIconSize, color: Colors.grey[700]),
                          const SizedBox(width: _kSmallGap),
                          Text(
                            'Transcript',
                            style: TextStyle(
                              fontSize: _kHeaderTextSize,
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
                                      size: _kTranscriptEmptyIconSize,
                                      color: Colors.grey[400],
                                    ),
                                    const SizedBox(
                                        height: _kTranscriptEmptyGap),
                                    Text(
                                      'No transcript available',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: _kTranscriptFontSize,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : SingleChildScrollView(
                              padding:
                                  const EdgeInsets.all(_kTranscriptPadding),
                              child: _buildTranscriptContent(
                                  currentRecording.transcript),
                            ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: _kLargeGap),

            // Audio controls section (only if audio file exists)
            if (currentRecording.audioFilePath.isNotEmpty) ...[
              // Timeline slider for seeking through the recording
              Slider(
                min: _kSliderMin,
                max: _totalDuration.inSeconds.toDouble() > 0
                    ? _totalDuration.inSeconds.toDouble()
                    : _kSliderDefaultMax,
                label: currentTimeFormatted,
                value: _currentPosition.inSeconds.toDouble(),
                onChanged: (value) {
                  _audioPlayer.seek(Duration(seconds: value.round()));
                },
              ),
              // Display current position and total duration
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: _kSliderHorizontalPadding),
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
              const SizedBox(height: _kSliderVerticalGap),
              // Playback control buttons: backward, play/pause, forward
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Skip backward 10 seconds button
                  SizedBox(
                    width: _kBackButtonSize,
                    height: _kBackButtonSize,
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
                    width: _kPlayButtonSize,
                    height: _kPlayButtonSize,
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
                    width: _kForwardButtonSize,
                    height: _kForwardButtonSize,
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
            const SizedBox(height: _kLargeGap),
          ],
        ),
      ),
    );
  }
}
