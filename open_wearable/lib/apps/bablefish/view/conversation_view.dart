import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/bablefish_app.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/share_room_view.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/gesture_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/room_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/voice_command_view_model.dart';
import 'package:provider/provider.dart';

/// Main conversation view displayed when a user is in an active room.
///
/// Handles three primary states:
/// 1. Loading/Syncing: Room data is being loaded or the room was closed
/// 2. Waiting: Waiting for a conversation partner to join
/// 3. Active: Connected with a partner and ready for conversation
///
/// Provides functionality to leave the room with a confirmation dialog.
class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key});

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage>
    with WidgetsBindingObserver {
  // Layout / style constants
  static const double _kPadding = 16.0;
  static const double _kSpacingXSmall = 4.0;
  static const double _kSpacingSmall = 8.0;
  static const double _kSpacingMedium = 16.0;

  static const double _kSpeakingIndicatorHeight = 30.0;

  static const double _kIconSizeSmall = 16.0;
  static const double _kIconSizeLarge = 64.0;

  static const double _kFontSizeTitle = 18.0;
  static const double _kFontSizeBody = 14.0;
  static const double _kFontSizeSmall = 12.0;

  static const double _kBadgeHorizontal = 12.0;
  static const double _kBadgeVertical = 4.0;
  static const double _kBadgeRadius = 12.0;
  static const double _kSpeakingRadius = 16.0;

  static const double _kCardMarginVertical = 4.0;
  static const double _kCardMarginHorizontal = 8.0;

  static const double _kVolumeMin = 0.0;
  static const double _kVolumeMax = 100.0;
  static const int _kVolumeDivisions = 100;
  static const double _kVolumePercentWidth = 40.0;

  static const double _kBottomSpacing = 50.0;

  static const double _kColorTransparencyAlpha = 0.2;
  static const double _kLoadingIndicatorWidth = 2;

  static const double _defaultVolume = 80;
  static const int _kScrollDuration = 300;

  // Track local volume state
  double? _currentVolume;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Setup gesture callback for earable double-click to leave room
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gestureViewModel = context.read<GestureViewModel>();
      gestureViewModel.setupGestureCallbacks(
        onVoiceCommandTrigger: () async {
          final voiceCommandViewModel = context.read<VoiceCommandViewModel>();
          await voiceCommandViewModel.startListening();
          await voiceCommandViewModel.startListening();
        },
        onLeaveRoom: () async {
          // Use existing _leaveRoom method without confirmation
          _leaveRoom(false);
        },
        isInRoom: () => true, // Always in room when in ConversationPage
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  /// Handles the room leaving process with user confirmation.
  ///
  /// Shows a confirmation dialog before leaving. On confirmation:
  /// - Calls the view model to leave the room
  /// - Navigates back to HomePage and then to BablefishView
  void _leaveRoom(bool requiresConfirmation) async {
    final roomViewModel = context.read<RoomViewModel>();
    final settingsViewModel = context.read<SettingsViewModel>();
    final user = settingsViewModel.user;

    bool? confirmed = false;

    // Show confirmation dialog
    if (requiresConfirmation) {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Leave Room?'),
          content: const Text(
            'Do you want to leave this room? This action cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
    } else {
      confirmed = true;
    }

    if (confirmed == true) {
      if (roomViewModel.currentRoom != null) {
        await roomViewModel.leaveRoom(user);
      }

      // Navigate back to HomePage
      if (mounted) {
        await Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (context) => const BablefishApp(),
          ), // Remove all previous routes
        );
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: Duration(milliseconds: _kScrollDuration),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    int previousTranscriptLength = 0;
    final settingsViewModel = context.read<SettingsViewModel>();
    final roomViewModel = context.watch<RoomViewModel>();
    final conversationViewModel = context.watch<ConversationViewModel>();
    final user = settingsViewModel.user;
    final room = roomViewModel.currentRoom;

    debugPrint(
      "-------------------------------Error: ${conversationViewModel.hasTranslationError} ",
    );
    debugPrint(
      "-------------------------------Active: ${conversationViewModel.isTranslationActive}",
    );

    // Initialize volume from user settings if not set
    _currentVolume ??= user.ttsVolume.toDouble();

    if (conversationViewModel.transcript.length > previousTranscriptLength) {
      _scrollToBottom();
    }
    previousTranscriptLength = conversationViewModel.transcript.length;

    return PopScope(
      canPop: false, // Block all back navigation
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        // Show confirmation when back is attempted
        _leaveRoom(true);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Conversation'),
          automaticallyImplyLeading: false, // Remove back button
          actions: [
            // Mute/unmute microphone toggle
            IconButton(
              onPressed: () {
                conversationViewModel.toggleMute();
              },
              icon: Icon(
                conversationViewModel.isMuted ? Icons.mic_off : Icons.mic,
              ),
              tooltip: conversationViewModel.isMuted ? 'Unmute' : 'Mute',
            ),
            IconButton(
              onPressed: () async {
                _leaveRoom(true);
              },
              icon: const Icon(Icons.call_end),
            ),
          ],
        ),
        body: Container(
          padding: EdgeInsets.all(_kPadding),
          width: double.infinity,
          child: Builder(
            builder: (context) {
              // State 1: Loading - Room data is being synced or room was closed by host
              if (room == null) {
                // Schedule navigation after build is complete
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    _leaveRoom(false);
                  }
                });
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: _kSpacingMedium),
                      Text('Syncing room status...'),
                    ],
                  ),
                );
              }

              // State 2: Waiting - Partner has left, waiting for someone to join
              if (room.status == RoomStatus.waiting) {
                return ShareRoomPage(roomCode: room.roomCode);
              }

              // State 3: Active - Connected with partner, conversation is active
              // Determine if current user is the host or guest
              final bool isHost = room.host.userId == user.userId;
              // Get partner's username (guest if user is host, host if user is guest)
              final String partnerUsername =
                  (isHost ? room.guest?.username : room.host.username) ??
                      'Partner';
              // Get partner's language preference
              final Languages? partnerLanguage =
                  isHost ? room.guest?.language : room.host.language;

              // Check if we're in landscape mode
              final isLandscape =
                  MediaQuery.of(context).orientation == Orientation.landscape;

              return Column(
                children: [
                  // Scrollable header section for landscape mode
                  if (isLandscape)
                    _buildLandscapeHeader(
                      context,
                      partnerUsername,
                      partnerLanguage,
                      user,
                      conversationViewModel,
                    )
                  else
                    _buildPortraitHeader(
                      context,
                      partnerUsername,
                      partnerLanguage,
                      user,
                      conversationViewModel,
                    ),
                  const Divider(),
                  // Transcript display
                  Expanded(
                    child: conversationViewModel.transcript.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.mic_none,
                                  size: _kIconSizeLarge,
                                  color: Colors.grey,
                                ),
                                SizedBox(height: _kSpacingMedium),
                                Text(
                                  'Start speaking...',
                                  style: TextStyle(
                                    fontSize: _kFontSizeTitle,
                                    color: Colors.grey,
                                  ),
                                ),
                                SizedBox(height: _kSpacingSmall),
                                Text(
                                  'Your conversation will appear here',
                                  style: TextStyle(
                                    fontSize: _kFontSizeBody,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            reverse: false,
                            controller: _scrollController,
                            padding: EdgeInsets.all(_kPadding),
                            itemCount: conversationViewModel.transcript.length,
                            itemBuilder: (context, index) {
                              final message =
                                  conversationViewModel.transcript[index];
                              final isOwnASR = message.contains('You:');
                              final isPartnerMT = message.contains('Partner:');

                              // Determine color and icon
                              Color cardColor;
                              IconData iconData;
                              Color iconColor;
                              String displayMessage = message;

                              if (isOwnASR) {
                                cardColor = Colors.blue.shade50;
                                iconData = Icons.mic;
                                iconColor = Colors.blue;
                              } else if (isPartnerMT) {
                                displayMessage = message.replaceFirst(
                                  'Partner:',
                                  '$partnerUsername:',
                                );
                                cardColor = Colors.purple.shade50;
                                iconData = Icons.translate;
                                iconColor = Colors.purple;
                              } else {
                                cardColor = Colors.grey.shade50;
                                iconData = Icons.text_fields;
                                iconColor = Colors.grey;
                              }

                              return Card(
                                margin: EdgeInsets.symmetric(
                                  vertical: _kCardMarginVertical,
                                  horizontal: _kCardMarginHorizontal,
                                ),
                                color: cardColor,
                                child: ListTile(
                                  leading: Icon(
                                    iconData,
                                    color: iconColor,
                                  ),
                                  title: Text(
                                    displayMessage,
                                    style: const TextStyle(
                                      fontSize: _kFontSizeBody,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  // Volume control - more compact in landscape
                  _buildVolumeControl(
                    context,
                    user,
                    settingsViewModel,
                    conversationViewModel,
                    isLandscape,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Builds the header for portrait mode with full info.
  Widget _buildPortraitHeader(
    BuildContext context,
    String partnerUsername,
    Languages? partnerLanguage,
    User user,
    ConversationViewModel conversationViewModel,
  ) {
    return Column(
      children: [
        SizedBox(height: _kSpacingMedium),
        // Display connection information
        Row(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Expanded(
              child: Column(
                children: [
                  Text(
                    'Partner:',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  SizedBox(height: _kSpacingXSmall),
                  Text(
                    partnerUsername,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                  ),
                  // Show partner's language if available
                  if (partnerLanguage != null)
                    Text(
                      '(${partnerLanguage.name})',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  SizedBox(height: _kSpacingSmall),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    'You:',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  SizedBox(height: _kSpacingXSmall),
                  Text(
                    user.username,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                  ),
                  // Show own language
                  Text(
                    '(${user.language.name})',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  SizedBox(height: _kSpacingSmall),
                ],
              ),
            ),
          ],
        ),
        // Translation status
        if (conversationViewModel.hasTranslationError)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: _kBadgeHorizontal,
              vertical: _kBadgeVertical,
            ),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: _kColorTransparencyAlpha),
              borderRadius: BorderRadius.circular(_kBadgeRadius),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: _kIconSizeSmall,
                  color: Colors.red,
                ),
                SizedBox(width: _kSpacingXSmall),
                Text(
                  'Translation failed',
                  style: const TextStyle(color: Colors.red),
                ),
              ],
            ),
          )
        else if (conversationViewModel.isTranslationActive)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: _kBadgeHorizontal,
              vertical: _kBadgeVertical,
            ),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: _kColorTransparencyAlpha),
              borderRadius: BorderRadius.circular(_kBadgeRadius),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.mic,
                  size: _kIconSizeSmall,
                  color: Colors.green,
                ),
                SizedBox(width: _kSpacingXSmall),
                Text(
                  conversationViewModel.translationStatus.displayName,
                  style: const TextStyle(color: Colors.green),
                ),
              ],
            ),
          ),
        // Recording status indicator
        if (conversationViewModel.isTranslationActive)
          Padding(
            padding: EdgeInsets.only(top: _kSpacingSmall),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: _kBadgeHorizontal,
                vertical: _kBadgeVertical,
              ),
              decoration: BoxDecoration(
                color: conversationViewModel.isRecording
                    ? Colors.red.withValues(alpha: _kColorTransparencyAlpha)
                    : Colors.grey.withValues(alpha: _kColorTransparencyAlpha),
                borderRadius: BorderRadius.circular(_kBadgeRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    conversationViewModel.isRecording
                        ? Icons.fiber_manual_record
                        : Icons.fiber_manual_record_outlined,
                    size: _kIconSizeSmall,
                    color: conversationViewModel.isRecording
                        ? Colors.red
                        : Colors.grey,
                  ),
                  SizedBox(width: _kSpacingXSmall),
                  Text(
                    conversationViewModel.isRecording
                        ? 'Recording'
                        : 'Not recording',
                    style: TextStyle(
                      color: conversationViewModel.isRecording
                          ? Colors.red
                          : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),
        // Partner speaking indicator
        Container(
          height: _kSpeakingIndicatorHeight,
          margin: EdgeInsets.only(top: _kSpacingSmall),
          child: conversationViewModel.isPartnerSpeaking
              ? Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: _kBadgeHorizontal,
                    vertical: _kBadgeVertical,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange
                        .withValues(alpha: _kColorTransparencyAlpha),
                    borderRadius: BorderRadius.circular(_kSpeakingRadius),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: _kIconSizeSmall,
                        height: _kIconSizeSmall,
                        child: CircularProgressIndicator(
                          strokeWidth: _kLoadingIndicatorWidth,
                          color: Colors.orange,
                        ),
                      ),
                      SizedBox(width: _kSpacingSmall),
                      Flexible(
                        child: Text(
                          '$partnerUsername is speaking...',
                          style: const TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                )
              : null,
        ),
      ],
    );
  }

  /// Builds the header for landscape mode - compact single row.
  Widget _buildLandscapeHeader(
    BuildContext context,
    String partnerUsername,
    Languages? partnerLanguage,
    User user,
    ConversationViewModel conversationViewModel,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Partner info
          Text(
            '$partnerUsername (${partnerLanguage?.name ?? ""})',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          SizedBox(width: _kSpacingMedium),
          Icon(Icons.swap_horiz, size: _kIconSizeSmall),
          SizedBox(width: _kSpacingMedium),
          // User info
          Text(
            '${user.username} (${user.language.name})',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          SizedBox(width: _kSpacingMedium),
          // Translation status - Error or Active
          if (conversationViewModel.hasTranslationError)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: _kSpacingSmall,
                vertical: _kSpacingXSmall,
              ),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: _kColorTransparencyAlpha),
                borderRadius: BorderRadius.circular(_kBadgeRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: _kIconSizeSmall,
                    color: Colors.red,
                  ),
                  SizedBox(width: _kSpacingXSmall),
                  Text(
                    'Translation failed',
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: _kFontSizeSmall,
                    ),
                  ),
                ],
              ),
            )
          else if (conversationViewModel.isTranslationActive)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: _kSpacingSmall,
                vertical: _kSpacingXSmall,
              ),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: _kColorTransparencyAlpha),
                borderRadius: BorderRadius.circular(_kBadgeRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.mic,
                    size: _kIconSizeSmall,
                    color: Colors.green,
                  ),
                  SizedBox(width: _kSpacingXSmall),
                  Text(
                    conversationViewModel.translationStatus.displayName,
                    style: const TextStyle(
                      color: Colors.green,
                      fontSize: _kFontSizeSmall,
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(width: _kSpacingSmall),
          // Partner speaking indicator
          if (conversationViewModel.isPartnerSpeaking)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: _kSpacingSmall,
                vertical: _kSpacingXSmall,
              ),
              decoration: BoxDecoration(
                color:
                    Colors.orange.withValues(alpha: _kColorTransparencyAlpha),
                borderRadius: BorderRadius.circular(_kSpeakingRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: _kIconSizeSmall,
                    height: _kIconSizeSmall,
                    child: CircularProgressIndicator(
                      strokeWidth: _kLoadingIndicatorWidth,
                      color: Colors.orange,
                    ),
                  ),
                  SizedBox(width: _kSpacingXSmall),
                  Flexible(
                    child: Text(
                      '$partnerUsername speaking...',
                      style: const TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.w500,
                        fontSize: _kFontSizeSmall,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
          // Recording status indicator
          if (conversationViewModel.isTranslationActive)
            Padding(
              padding: EdgeInsets.only(left: _kSpacingSmall),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: _kSpacingSmall,
                  vertical: _kSpacingXSmall,
                ),
                decoration: BoxDecoration(
                  color: conversationViewModel.isRecording
                      ? Colors.red.withValues(alpha: _kColorTransparencyAlpha)
                      : Colors.grey.withValues(alpha: _kColorTransparencyAlpha),
                  borderRadius: BorderRadius.circular(_kBadgeRadius),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      conversationViewModel.isRecording
                          ? Icons.fiber_manual_record
                          : Icons.fiber_manual_record_outlined,
                      size: _kIconSizeSmall,
                      color: conversationViewModel.isRecording
                          ? Colors.red
                          : Colors.grey,
                    ),
                    SizedBox(width: _kSpacingXSmall),
                    Text(
                      conversationViewModel.isRecording
                          ? 'Recording'
                          : 'Not recording',
                      style: TextStyle(
                        color: conversationViewModel.isRecording
                            ? Colors.red
                            : Colors.grey,
                        fontSize: _kFontSizeSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Builds the volume control section.
  Widget _buildVolumeControl(
    BuildContext context,
    User user,
    SettingsViewModel settingsViewModel,
    ConversationViewModel conversationViewModel,
    bool isLandscape,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isLandscape)
          const Text(
            'TTS Volume',
            style: TextStyle(
              fontSize: _kFontSizeTitle,
              fontWeight: FontWeight.w700,
            ),
          ),
        Row(
          children: <Widget>[
            IconButton(
              icon: Icon(
                _currentVolume! > 0 ? Icons.volume_up : Icons.volume_off,
                color: _currentVolume! > 0 ? Colors.blue : Colors.grey,
              ),
              onPressed: () {
                setState(() {
                  if (_currentVolume! > 0) {
                    // Mute: save current volume and set to 0
                    _currentVolume = 0;
                  } else {
                    // Unmute: restore to saved volume or default 80
                    _currentVolume = user.ttsVolume.toDouble();
                    if (_currentVolume == 0) {
                      _currentVolume = _defaultVolume;
                    }
                  }
                });
                // Update translator service immediately
                conversationViewModel.translatorService
                    .setTTSVolume(_currentVolume!.round());
              },
            ),
            Expanded(
              child: Slider(
                value: _currentVolume!,
                min: _kVolumeMin,
                max: _kVolumeMax,
                divisions: _kVolumeDivisions,
                label: _currentVolume!.round().toString(),
                onChanged: (double value) {
                  setState(() {
                    _currentVolume = value;
                  });
                  // Update the volume in the translator service immediately
                  conversationViewModel.translatorService
                      .setTTSVolume(value.round());
                },
                onChangeEnd: (double value) async {
                  // Save to user settings when the user finishes dragging
                  final newUser = User(
                    userId: user.userId,
                    username: user.username,
                    language: user.language,
                    ltToken: user.ltToken,
                    allowRecording: user.allowRecording,
                    ttsVolume: value.round(),
                  );
                  await settingsViewModel.updateSettings(newUser);
                },
              ),
            ),
            SizedBox(
              width: _kVolumePercentWidth,
              child: Text(
                '${_currentVolume!.round()}%',
                style: const TextStyle(fontSize: _kFontSizeBody),
              ),
            ),
          ],
        ),
        if (!isLandscape) SizedBox(height: _kBottomSpacing),
      ],
    );
  }
}
