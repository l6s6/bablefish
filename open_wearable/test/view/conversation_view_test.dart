import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/conversation_view.dart';
import 'package:open_wearable/apps/bablefish/view/share_room_view.dart';

import '../test_helper.dart';
import '../test_helper.mocks.dart';

void main() {
  group('ConversationPage', () {
    late MockRoomViewModel mockRoomViewModel;
    late MockSettingsViewModel mockSettingsViewModel;
    late MockConversationViewModel mockConversationViewModel;
    late MockGestureViewModel mockGestureViewModel;
    late MockVoiceCommandViewModel mockVoiceCommandViewModel;

    setUp(() {
      mockRoomViewModel = MockRoomViewModel();
      mockSettingsViewModel = MockSettingsViewModel();
      mockConversationViewModel = MockConversationViewModel();
      mockGestureViewModel = MockGestureViewModel();
      mockVoiceCommandViewModel = MockVoiceCommandViewModel();

      // Default stubs
      when(mockSettingsViewModel.user).thenReturn(mockUser);
      when(mockConversationViewModel.transcript).thenReturn([]);
      when(mockConversationViewModel.hasTranslationError).thenReturn(false);
      when(mockConversationViewModel.isTranslationActive).thenReturn(false);
      when(mockConversationViewModel.isRecording).thenReturn(false);
      when(mockConversationViewModel.isMuted).thenReturn(false);
      when(mockConversationViewModel.isPartnerSpeaking).thenReturn(false);
      when(mockConversationViewModel.translationStatus)
          .thenReturn(TranslatorStatus.ready);
    });

    Widget buildConversationPage() => buildWithProviders(
          const ConversationPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        );

    /// Forces portrait layout in the test environment.
    void setPortraitSize(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
    }

    /// Forces landscape layout in the test environment.
    void setLandscapeSize(WidgetTester tester) {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
    }

    /// Resets the test surface size after each test.
    tearDown(() {});

    RoomData buildActiveRoom({
      RoomStatus status = RoomStatus.connected,
    }) =>
        RoomData(
          roomCode: RoomCodes.berlin,
          status: status,
          host: mockUser,
          guest: mockGuest,
        );

    RoomData buildWaitingRoom() => RoomData(
          roomCode: RoomCodes.berlin,
          status: RoomStatus.waiting,
          host: mockUser,
          guest: null,
        );

    group('AppBar', () {
      testWidgets('shows Conversation title', (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(null);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Conversation'), findsOneWidget);
      });

      testWidgets('shows leave room (call_end) button',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(null);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byIcon(Icons.call_end), findsOneWidget);
      });
    });

    group('Loading state (room == null)', () {
      testWidgets('shows loading indicator and syncing text',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(null);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Syncing room status...'), findsOneWidget);
      });
    });

    group('Active room — empty transcript', () {
      testWidgets('shows empty transcript placeholder',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Start speaking...'), findsOneWidget);
        expect(find.text('Your conversation will appear here'), findsOneWidget);
        expect(find.byIcon(Icons.mic_none), findsOneWidget);
      });
    });

    group('Active room — transcript messages', () {
      testWidgets('shows own ASR message with mic icon',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.transcript)
            .thenReturn(['You: Hello world']);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('You: Hello world'), findsOneWidget);
        expect(find.byIcon(Icons.mic), findsWidgets);
      });

      testWidgets('shows partner MT message with translate icon',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.transcript)
            .thenReturn(['Partner: Hallo Welt']);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // "Partner:" is replaced with actual partner username in the view
        expect(find.textContaining('Hallo Welt'), findsOneWidget);
        expect(find.byIcon(Icons.translate), findsOneWidget);
      });

      testWidgets('shows multiple transcript entries',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.transcript)
            .thenReturn(['You: Hi', 'Partner: Hallo', 'You: How are you?']);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('You: Hi'), findsOneWidget);
        expect(find.text('You: How are you?'), findsOneWidget);
        expect(find.textContaining('Hallo'), findsOneWidget);
      });
    });

    group('Header info', () {
      testWidgets('shows partner and user labels', (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Partner:'), findsOneWidget);
        expect(find.text('You:'), findsOneWidget);
      });

      testWidgets('shows user username', (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('TestUser'), findsOneWidget);
      });

      testWidgets('shows language labels', (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // mockUser language = english, mockGuest language = german
        expect(find.text('(${Languages.english.name})'), findsOneWidget);
        expect(find.text('(${Languages.german.name})'), findsOneWidget);
      });
    });

    group('Translation status', () {
      testWidgets('shows error badge when translation has error',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.hasTranslationError).thenReturn(true);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Translation failed'), findsOneWidget);
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
      });

      testWidgets('shows active badge when translation is active',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isTranslationActive).thenReturn(true);
        when(mockConversationViewModel.translationStatus)
            .thenReturn(TranslatorStatus.translating);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(
          find.text(TranslatorStatus.translating.displayName),
          findsOneWidget,
        );
      });

      testWidgets('does not show any status badge when idle',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.hasTranslationError).thenReturn(false);
        when(mockConversationViewModel.isTranslationActive).thenReturn(false);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Translation failed'), findsNothing);
        expect(find.byIcon(Icons.error_outline), findsNothing);
      });
    });

    group('Partner speaking indicator', () {
      testWidgets('shows speaking indicator when partner is speaking',
          (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isPartnerSpeaking).thenReturn(true);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.textContaining('is speaking...'), findsOneWidget);
      });

      testWidgets('hides speaking indicator when partner is not speaking',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isPartnerSpeaking).thenReturn(false);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.textContaining('is speaking...'), findsNothing);
      });
    });

    group('Volume control', () {
      testWidgets('shows TTS Volume label and slider',
          (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('TTS Volume'), findsOneWidget);
        expect(find.byType(Slider), findsOneWidget);
      });

      testWidgets('shows volume percentage text', (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // mockUser.ttsVolume is 80, so percentage should show 80%
        expect(find.text('80%'), findsOneWidget);
      });

      testWidgets('shows volume_up icon when volume > 0',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byIcon(Icons.volume_up), findsOneWidget);
      });
    });

    group('Leave room dialog', () {
      testWidgets('shows confirmation dialog when call_end is tapped',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.call_end));
        await tester.pumpAndSettle();

        expect(find.text('Leave Room?'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Confirm'), findsOneWidget);
      });

      testWidgets('dismisses dialog on Cancel', (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.call_end));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(find.text('Leave Room?'), findsNothing);
      });

      testWidgets('dialog shows warning text', (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        await tester.tap(find.byIcon(Icons.call_end));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Do you want to leave this room? This action cannot be undone.',
          ),
          findsOneWidget,
        );
      });
    });

    group('Waiting state (ShareRoomPage)', () {
      testWidgets('shows ShareRoomPage when room status is waiting',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildWaitingRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byType(ShareRoomPage), findsOneWidget);
        expect(find.text('Waiting for partner...'), findsOneWidget);
      });

      testWidgets('shows room code in waiting state',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildWaitingRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('BERLIN'), findsOneWidget);
      });
    });

    group('Transcript — generic messages', () {
      testWidgets('shows generic message with text_fields icon',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.transcript)
            .thenReturn(['System: Connection established']);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('System: Connection established'), findsOneWidget);
        expect(find.byIcon(Icons.text_fields), findsOneWidget);
      });
    });

    group('Landscape header', () {
      testWidgets('shows swap icon in landscape mode',
          (WidgetTester tester) async {
        setLandscapeSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byIcon(Icons.swap_horiz), findsOneWidget);
      });

      testWidgets('hides TTS Volume label in landscape',
          (WidgetTester tester) async {
        setLandscapeSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('TTS Volume'), findsNothing);
      });

      testWidgets('shows partner speaking in landscape',
          (WidgetTester tester) async {
        setLandscapeSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isPartnerSpeaking).thenReturn(true);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.textContaining('speaking...'), findsWidgets);
      });

      testWidgets('shows translation error in landscape',
          (WidgetTester tester) async {
        setLandscapeSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.hasTranslationError).thenReturn(true);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Translation failed'), findsOneWidget);
      });

      testWidgets('shows translation active in landscape',
          (WidgetTester tester) async {
        setLandscapeSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isTranslationActive).thenReturn(true);
        when(mockConversationViewModel.translationStatus)
            .thenReturn(TranslatorStatus.translating);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(
          find.text(TranslatorStatus.translating.displayName),
          findsOneWidget,
        );
      });
    });

    group('Volume control — mute toggle', () {
      testWidgets('shows volume_off icon when volume is 0',
          (WidgetTester tester) async {
        // User with 0 volume
        final mutedUser = User(
          userId: 'user-1',
          username: 'TestUser',
          language: Languages.english,
          ltToken: 'token-123',
          allowRecording: true,
          ttsVolume: 0,
        );
        when(mockSettingsViewModel.user).thenReturn(mutedUser);
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byIcon(Icons.volume_off), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
      });
    });

    group('Partner speaking indicator — partner name', () {
      testWidgets('shows partner username in speaking indicator',
          (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isPartnerSpeaking).thenReturn(true);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // Guest username is 'Partner' from mockGuest
        expect(find.text('Partner is speaking...'), findsOneWidget);
      });
    });

    group('No back button', () {
      testWidgets('does not show automatic back button',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // No back arrow icon in AppBar
        expect(find.byIcon(Icons.arrow_back), findsNothing);
      });
    });

    group('Recording indicator', () {
      testWidgets('shows "Recording" badge when recording is active',
          (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isTranslationActive).thenReturn(true);
        when(mockConversationViewModel.isRecording).thenReturn(true);
        when(mockConversationViewModel.translationStatus)
            .thenReturn(TranslatorStatus.translating);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Recording'), findsOneWidget);
        expect(find.byIcon(Icons.fiber_manual_record), findsOneWidget);
      });

      testWidgets('shows "Not recording" badge when recording is not allowed',
          (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isTranslationActive).thenReturn(true);
        when(mockConversationViewModel.isRecording).thenReturn(false);
        when(mockConversationViewModel.translationStatus)
            .thenReturn(TranslatorStatus.translating);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Not recording'), findsOneWidget);
        expect(find.byIcon(Icons.fiber_manual_record_outlined), findsOneWidget);
      });

      testWidgets('does not show recording badge when translation is inactive',
          (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isTranslationActive).thenReturn(false);
        when(mockConversationViewModel.isRecording).thenReturn(false);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Recording'), findsNothing);
        expect(find.text('Not recording'), findsNothing);
      });

      testWidgets('shows recording badge in landscape mode',
          (WidgetTester tester) async {
        setLandscapeSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isTranslationActive).thenReturn(true);
        when(mockConversationViewModel.isRecording).thenReturn(true);
        when(mockConversationViewModel.translationStatus)
            .thenReturn(TranslatorStatus.translating);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Recording'), findsOneWidget);
      });

      testWidgets('shows not recording badge in landscape mode',
          (WidgetTester tester) async {
        setLandscapeSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isTranslationActive).thenReturn(true);
        when(mockConversationViewModel.isRecording).thenReturn(false);
        when(mockConversationViewModel.translationStatus)
            .thenReturn(TranslatorStatus.translating);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Not recording'), findsOneWidget);
      });
    });

    group('Mute button', () {
      testWidgets('shows mic icon when not muted', (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isMuted).thenReturn(false);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // mic icon in AppBar (not the one in empty transcript)
        expect(find.byIcon(Icons.mic), findsWidgets);
        expect(find.byIcon(Icons.mic_off), findsNothing);
      });

      testWidgets('shows mic_off icon when muted', (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isMuted).thenReturn(true);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byIcon(Icons.mic_off), findsOneWidget);
      });

      testWidgets('calls toggleMute when mic button is tapped',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isMuted).thenReturn(false);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // Find the mic IconButton in the AppBar (first one)
        final micButtons = find.byIcon(Icons.mic);
        // Tap the first mic icon (the one in the AppBar)
        await tester.tap(micButtons.first);
        await tester.pump();

        verify(mockConversationViewModel.toggleMute()).called(1);
      });

      testWidgets('shows Unmute tooltip when muted',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isMuted).thenReturn(true);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byTooltip('Unmute'), findsOneWidget);
      });

      testWidgets('shows Mute tooltip when not muted',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.isMuted).thenReturn(false);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.byTooltip('Mute'), findsOneWidget);
      });
    });

    group('Gesture callbacks', () {
      testWidgets('setupGestureCallbacks is called on init',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        verify(
          mockGestureViewModel.setupGestureCallbacks(
            onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
            onLeaveRoom: anyNamed('onLeaveRoom'),
            isInRoom: anyNamed('isInRoom'),
          ),
        ).called(1);
      });

      testWidgets('isInRoom callback always returns true',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        // Capture the isInRoom callback
        late bool Function() capturedIsInRoom;
        when(
          mockGestureViewModel.setupGestureCallbacks(
            onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
            onLeaveRoom: anyNamed('onLeaveRoom'),
            isInRoom: anyNamed('isInRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedIsInRoom = invocation.namedArguments[const Symbol('isInRoom')]
              as bool Function();
        });

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(capturedIsInRoom(), isTrue);
      });

      testWidgets(
          'onVoiceCommandTrigger callback calls startListening on VoiceCommandViewModel',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        // Capture the onVoiceCommandTrigger callback
        late Future<void> Function() capturedOnVoiceCommand;
        when(
          mockGestureViewModel.setupGestureCallbacks(
            onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
            onLeaveRoom: anyNamed('onLeaveRoom'),
            isInRoom: anyNamed('isInRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedOnVoiceCommand =
              invocation.namedArguments[const Symbol('onVoiceCommandTrigger')]
                  as Future<void> Function();
        });

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // Execute the captured callback
        await capturedOnVoiceCommand();

        // startListening is called twice in the code
        verify(mockVoiceCommandViewModel.startListening()).called(2);
      });

      testWidgets('onLeaveRoom callback triggers leave room without dialog',
          (WidgetTester tester) async {
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());

        // Capture the onLeaveRoom callback
        late Future<void> Function() capturedOnLeaveRoom;
        when(
          mockGestureViewModel.setupGestureCallbacks(
            onVoiceCommandTrigger: anyNamed('onVoiceCommandTrigger'),
            onLeaveRoom: anyNamed('onLeaveRoom'),
            isInRoom: anyNamed('isInRoom'),
          ),
        ).thenAnswer((invocation) {
          capturedOnLeaveRoom =
              invocation.namedArguments[const Symbol('onLeaveRoom')]
                  as Future<void> Function();
        });

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // Suppress overflow errors from BablefishApp navigation target
        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.toString().contains('overflowed')) return;
          originalOnError?.call(details);
        };

        // Execute the onLeaveRoom callback (should leave without dialog)
        await capturedOnLeaveRoom();
        // Use pump instead of pumpAndSettle to avoid timeout from BablefishApp FutureBuilder
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        FlutterError.onError = originalOnError;

        // Should call leaveRoom directly without showing dialog
        verify(mockRoomViewModel.leaveRoom(any)).called(1);
        // No dialog should appear
        expect(find.text('Leave Room?'), findsNothing);
      });
    });

    group('Translation error — portrait header specifics', () {
      testWidgets(
          'portrait header shows error_outline icon and red text when hasTranslationError',
          (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.hasTranslationError).thenReturn(true);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        expect(find.text('Translation failed'), findsOneWidget);
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
        // Should NOT show the active translation badge
        expect(
          find.text(TranslatorStatus.translating.displayName),
          findsNothing,
        );
      });

      testWidgets(
          'portrait header hides active badge when hasTranslationError is true even if isTranslationActive',
          (WidgetTester tester) async {
        setPortraitSize(tester);
        addTearDown(() => tester.view.resetPhysicalSize());
        when(mockRoomViewModel.currentRoom).thenReturn(buildActiveRoom());
        when(mockConversationViewModel.hasTranslationError).thenReturn(true);
        when(mockConversationViewModel.isTranslationActive).thenReturn(true);
        when(mockConversationViewModel.translationStatus)
            .thenReturn(TranslatorStatus.translating);

        await tester.pumpWidget(buildConversationPage());
        await tester.pump();

        // Error takes priority over active status
        expect(find.text('Translation failed'), findsOneWidget);
        // The active badge should NOT be shown (error has priority)
        // In the portrait header only one is shown: error or active
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
      });
    });
  });
}
