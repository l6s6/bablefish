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

  // Layout / UI constants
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
  static const double _kContainerBorderRadius = 12.0;

  // Button sizes
  static const double _kBackButtonSize = 70.0;
  static const double _kPlayButtonSize = 100.0;
  static const double _kForwardButtonSize = 70.0;

  // Audio playback constants
  static const double _kSeekSeconds = 10.0;

  // Slider constants
  static const double _kSliderMin = 0.0;
  static const double _kSliderDefaultMax = 1.0;

  // Time formatting constants
  static const int _kMinTimeFormattedLength = 8;
  static const int _kDurationSplitIndex = 0;

  // Color opacity constants
  static const int _kTranscriptBgShade = 50;
  static const int _kTranscriptTextShade = 900;
  static const int _kButtonBgShade = 200;
  static const int _kButtonFgShade = 800;
  static const int _kPlayButtonShade = 800;
  static const int _kEmptyIconShade = 400;
  static const int _kEmptyTextShade = 600;

  // Elevation constant
  static const double _kButtonElevation = 0.0;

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
        print("Could not load audio file: $e");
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
  Widget _buildTranscriptContent(Recording recording) {
    final transcript = recording.transcript;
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
          bgColor = Colors.blue[_kTranscriptBgShade]!;
          textColor = Colors.blue[_kTranscriptTextShade]!;
          icon = Icons.mic;
          displayLine = line.replaceFirst('You:', 'You:');
        } else if (line.contains('Partner:')) {
          bgColor = Colors.purple[_kTranscriptBgShade]!;
          textColor = Colors.purple[_kTranscriptTextShade]!;
          icon = Icons.translate;
          displayLine =
              line.replaceFirst('Partner:', '${recording.partnerName}:');
        } else {
          bgColor = Colors.grey[_kTranscriptBgShade]!;
          textColor = Colors.grey[_kTranscriptTextShade]!;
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
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  /// Builds the audio controls widget (slider and playback buttons).
  Widget _buildAudioControls({
    required String currentTimeFormatted,
    required String durationFormatted,
    required bool isLandscape,
  }) {
    final double buttonScale = isLandscape ? 0.7 : 1.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Timeline slider for seeking through the recording
        Slider(
          min: _kSliderMin,
          max: _totalDuration.inSeconds.toDouble() > _kSliderMin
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
            horizontal: _kSliderHorizontalPadding,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                currentTimeFormatted,
                style: const TextStyle(color: Colors.grey),
              ),
              Text(
                durationFormatted,
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
        SizedBox(height: isLandscape ? _kSmallGap : _kSliderVerticalGap),
        // Playback control buttons: backward, play/pause, forward
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Skip backward 10 seconds button
            SizedBox(
              width: _kBackButtonSize * buttonScale,
              height: _kBackButtonSize * buttonScale,
              child: FittedBox(
                child: FloatingActionButton(
                  heroTag: 'backwards_button',
                  backgroundColor: Colors.grey[_kButtonBgShade],
                  foregroundColor: Colors.grey[_kButtonFgShade],
                  elevation: _kButtonElevation,
                  onPressed: _seekBackward,
                  child: const Icon(Icons.replay_10),
                ),
              ),
            ),
            // Play/Pause button (larger, primary action)
            SizedBox(
              width: _kPlayButtonSize * buttonScale,
              height: _kPlayButtonSize * buttonScale,
              child: FittedBox(
                child: FloatingActionButton(
                  heroTag: 'play_button',
                  backgroundColor: Colors.grey[_kPlayButtonShade],
                  foregroundColor: Colors.white,
                  elevation: _kButtonElevation,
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
            // Skip forward 10 seconds button
            SizedBox(
              width: _kForwardButtonSize * buttonScale,
              height: _kForwardButtonSize * buttonScale,
              child: FittedBox(
                child: FloatingActionButton(
                  heroTag: 'forwards_button',
                  backgroundColor: Colors.grey[_kButtonBgShade],
                  foregroundColor: Colors.grey[_kButtonFgShade],
                  elevation: _kButtonElevation,
                  onPressed: _seekForward,
                  child: const Icon(Icons.forward_10),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Builds the transcript section widget.
  Widget _buildTranscriptSection(Recording currentRecording) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(_kContainerBorderRadius),
        border: Border.all(color: Colors.grey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Transcript header
          Padding(
            padding: const EdgeInsets.all(_kTranscriptPadding),
            child: Row(
              children: [
                Icon(
                  Icons.article,
                  size: _kHeaderIconSize,
                  color: Colors.grey,
                ),
                const SizedBox(width: _kSmallGap),
                const Text(
                  'Transcript',
                  style: TextStyle(
                    fontSize: _kHeaderTextSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.grey),

          // Transcript content
          Expanded(
            child: currentRecording.transcript.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(_kSmallGap),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.speaker_notes_off,
                            size: _kTranscriptEmptyIconSize,
                            color: Colors.grey[_kEmptyIconShade],
                          ),
                          const SizedBox(
                            height: _kTranscriptEmptyGap,
                          ),
                          Text(
                            'No transcript available',
                            style: TextStyle(
                              color: Colors.grey[_kEmptyTextShade],
                              fontSize: _kTranscriptFontSize,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(_kTranscriptPadding),
                    child: _buildTranscriptContent(currentRecording),
                  ),
          ),
        ],
      ),
    );
  }

  /// Builds the portrait layout.
  Widget _buildPortraitLayout({
    required Recording currentRecording,
    required String currentTimeFormatted,
    required String durationFormatted,
  }) {
    return Column(
      children: <Widget>[
        // Display recording date and time range
        Text(
          "${DateFormat("MMM dd, yyyy HH:mm").format(currentRecording.startTime)} - ${DateFormat("HH:mm").format(currentRecording.endTime)}",
          style: const TextStyle(color: Colors.grey),
        ),
        Text(
          "Partner: ${currentRecording.partnerName}",
          style: const TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: _kLargeGap),

        // Transcript section
        Expanded(child: _buildTranscriptSection(currentRecording)),

        const SizedBox(height: _kLargeGap),

        // Audio controls section (only if audio file exists)
        if (currentRecording.audioFilePath.isNotEmpty)
          _buildAudioControls(
            currentTimeFormatted: currentTimeFormatted,
            durationFormatted: durationFormatted,
            isLandscape: false,
          ),
        const SizedBox(height: _kLargeGap),
      ],
    );
  }

  /// Builds the landscape layout with transcript on left and controls on right.
  Widget _buildLandscapeLayout({
    required Recording currentRecording,
    required String currentTimeFormatted,
    required String durationFormatted,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left side: Transcript section
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Display recording date and time range
              Text(
                "${DateFormat("MMM dd, yyyy HH:mm").format(currentRecording.startTime)} - ${DateFormat("HH:mm").format(currentRecording.endTime)}",
                style: const TextStyle(color: Colors.grey),
              ),
              Text(
                "Partner: ${currentRecording.partnerName}",
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: _kSmallGap),
              Expanded(child: _buildTranscriptSection(currentRecording)),
            ],
          ),
        ),
        const SizedBox(width: _kLargeGap),
        // Right side: Audio controls
        if (currentRecording.audioFilePath.isNotEmpty)
          Expanded(
            flex: 2,
            child: Center(
              child: SingleChildScrollView(
                child: _buildAudioControls(
                  currentTimeFormatted: currentTimeFormatted,
                  durationFormatted: durationFormatted,
                  isLandscape: true,
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watch for updates to the recording (e.g., title changes, favorite status)
    final Recording currentRecording =
        context.watch<RecordingViewModel>().recordings.firstWhere(
              (r) => r.id == widget._recording.id,
              orElse: () => widget._recording,
            );

    // Format durations for display (HH:MM:SS)
    String currentTimeFormatted = _currentPosition
        .toString()
        .split('.')
        .elementAt(_kDurationSplitIndex)
        .padLeft(_kMinTimeFormattedLength, '0');
    String durationFormatted = _totalDuration
        .toString()
        .split('.')
        .elementAt(_kDurationSplitIndex)
        .padLeft(_kMinTimeFormattedLength, '0');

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
      body: OrientationBuilder(
        builder: (context, orientation) {
          final bool isLandscape = orientation == Orientation.landscape;

          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(_kPagePadding),
            child: isLandscape
                ? _buildLandscapeLayout(
                    currentRecording: currentRecording,
                    currentTimeFormatted: currentTimeFormatted,
                    durationFormatted: durationFormatted,
                  )
                : _buildPortraitLayout(
                    currentRecording: currentRecording,
                    currentTimeFormatted: currentTimeFormatted,
                    durationFormatted: durationFormatted,
                  ),
          );
        },
      ),
    );
  }
}
