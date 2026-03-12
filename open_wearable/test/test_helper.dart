import 'package:flutter/material.dart';
import 'package:mockito/annotations.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/gesture_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/room_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/voice_command_view_model.dart';
import 'package:provider/provider.dart';

@GenerateNiceMocks([
  MockSpec<RoomViewModel>(),
  MockSpec<SettingsViewModel>(),
  MockSpec<ConversationViewModel>(),
  MockSpec<GestureViewModel>(),
  MockSpec<VoiceCommandViewModel>(),
  MockSpec<RecordingViewModel>(),
])
void main() {}

/// Default User
User get mockUser => User(
      userId: 'user-1',
      username: 'TestUser',
      language: Languages.english,
      ltToken: 'token-123',
      allowRecording: true,
      ttsVolume: 80,
    );

/// Default Guest User for Room Test
User get mockGuest => User(
      userId: 'user-2',
      username: 'Partner',
      language: Languages.german,
      ltToken: '',
      allowRecording: false,
      ttsVolume: 80,
    );

/// Wraps ein Widget in MaterialApp mit den benötigten Providern.
Widget buildWithProviders(
  Widget child, {
  RoomViewModel? roomViewModel,
  SettingsViewModel? settingsViewModel,
  ConversationViewModel? conversationViewModel,
  GestureViewModel? gestureViewModel,
  VoiceCommandViewModel? voiceCommandViewModel,
  RecordingViewModel? recordingViewModel,
}) {
  return MaterialApp(
    home: MultiProvider(
      providers: [
        if (roomViewModel != null)
          ChangeNotifierProvider<RoomViewModel>.value(value: roomViewModel),
        if (settingsViewModel != null)
          ChangeNotifierProvider<SettingsViewModel>.value(
            value: settingsViewModel,
          ),
        if (conversationViewModel != null)
          ChangeNotifierProvider<ConversationViewModel>.value(
            value: conversationViewModel,
          ),
        if (gestureViewModel != null)
          ChangeNotifierProvider<GestureViewModel>.value(
            value: gestureViewModel,
          ),
        if (voiceCommandViewModel != null)
          ChangeNotifierProvider<VoiceCommandViewModel>.value(
            value: voiceCommandViewModel,
          ),
        if (recordingViewModel != null)
          ChangeNotifierProvider<RecordingViewModel>.value(
              // ignore: require_trailing_commas
              value: recordingViewModel),
      ],
      child: child,
    ),
  );
}
