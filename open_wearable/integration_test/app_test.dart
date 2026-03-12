import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/model/room_codes.dart';
import 'package:open_wearable/apps/bablefish/model/room_data.dart';
import 'package:open_wearable/apps/bablefish/model/room_status.dart';
import 'package:open_wearable/apps/bablefish/model/translator_status.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/conversation_view.dart';
import 'package:open_wearable/apps/bablefish/view/recording_view.dart';
import 'package:open_wearable/apps/bablefish/view/recordings_list_view.dart';
import 'package:open_wearable/apps/bablefish/view/sessions_view.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';
import 'package:provider/provider.dart';

import '../test/test_helper.dart';
import '../test/test_helper.mocks.dart';

void main() {
  group('Pflichtenheft Scenarios - ', () {
    late MockRoomViewModel mockRoomViewModel;
    late MockSettingsViewModel mockSettingsViewModel;
    late MockConversationViewModel mockConversationViewModel;
    late MockGestureViewModel mockGestureViewModel;
    late MockVoiceCommandViewModel mockVoiceCommandViewModel;

    const testUser = User(
      userId: 'user-1',
      username: 'TestUser',
      language: Languages.english,
      ltToken: 'token-123',
      allowRecording: true,
      ttsVolume: 80,
    );

    setUp(() {
      mockRoomViewModel = MockRoomViewModel();
      mockSettingsViewModel = MockSettingsViewModel();
      mockConversationViewModel = MockConversationViewModel();
      mockGestureViewModel = MockGestureViewModel();
      mockVoiceCommandViewModel = MockVoiceCommandViewModel();

      when(mockSettingsViewModel.user).thenReturn(testUser);
      when(mockRoomViewModel.isLoading).thenReturn(false);
      when(mockRoomViewModel.currentRoom).thenReturn(null);
      when(mockConversationViewModel.transcript).thenReturn([]);
      when(mockConversationViewModel.hasTranslationError).thenReturn(false);
      when(mockConversationViewModel.isTranslationActive).thenReturn(false);
      when(mockConversationViewModel.isRecording).thenReturn(false);
      when(mockConversationViewModel.isMuted).thenReturn(false);
      when(mockConversationViewModel.isPartnerSpeaking).thenReturn(false);
      when(mockConversationViewModel.translationStatus)
          .thenReturn(TranslatorStatus.ready);
    });

    Widget buildSessionsPage() => buildWithProviders(
          const SessionsPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        );

    testWidgets('T1 & T2: Create, share and leave session', (tester) async {
      final waitingRoom = RoomData(
        roomCode: RoomCodes.berlin,
        host: testUser,
        status: RoomStatus.waiting,
      );

      when(mockRoomViewModel.createRoom(any)).thenAnswer((_) async {
        // Simulate room creation: update currentRoom mock
        when(mockRoomViewModel.currentRoom).thenReturn(waitingRoom);
        return true;
      });

      await tester.pumpWidget(buildSessionsPage());
      await tester.pump();

      // Verify SessionsPage is showing
      expect(find.text('Create Room'), findsOneWidget);
      expect(find.text('Join Room'), findsOneWidget);

      // Tap Create Room
      await tester.tap(find.text('Create Room'));
      await tester.pumpAndSettle();

      // Verify createRoom was called
      verify(mockRoomViewModel.createRoom(any)).called(1);

      // After successful creation, we navigate to ConversationPage
      // which shows ShareRoomPage (waiting state)
      expect(find.text('Conversation'), findsOneWidget);
      expect(find.text('Waiting for partner...'), findsOneWidget);
      // T2: Check if room was shared successfully
      expect(find.text('BERLIN'), findsOneWidget);

      // Leave the room via call_end button
      await tester.tap(find.byIcon(Icons.call_end));
      await tester.pumpAndSettle();

      // Confirmation dialog should appear
      expect(find.text('Leave Room?'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget);

      // Confirm leaving
      when(mockRoomViewModel.leaveRoom(any)).thenAnswer((_) async {});
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify leaveRoom was called
      verify(mockRoomViewModel.leaveRoom(any)).called(1);
    });

    testWidgets('T3: Join room via manual code and leave session',
        (tester) async {
      const hostUser = User(
        userId: 'host-1',
        username: 'HostUser',
        language: Languages.german,
        ltToken: 'host-token',
        allowRecording: true,
        ttsVolume: 80,
      );

      final connectedRoom = RoomData(
        roomCode: RoomCodes.paris,
        host: hostUser,
        guest: testUser,
        status: RoomStatus.connected,
      );

      when(mockRoomViewModel.joinRoom(any, any)).thenAnswer((_) async {
        when(mockRoomViewModel.currentRoom).thenReturn(connectedRoom);
        return true;
      });

      await tester.pumpWidget(buildSessionsPage());
      await tester.pump();

      // Verify SessionsPage is showing
      expect(find.text('Create Room'), findsOneWidget);
      expect(find.text('Join Room'), findsOneWidget);

      // Tap Join Room
      await tester.tap(find.text('Join Room'));
      await tester.pumpAndSettle();

      // Verify JoinRoomPage is visible
      expect(find.text('Input room code manually:'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Enter room code manually
      await tester.enterText(find.byType(TextField), 'paris');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // Verify joinRoom was called with the correct code
      verify(mockRoomViewModel.joinRoom('paris', any)).called(1);
      expect(find.text('Conversation'), findsOneWidget);
      expect(find.textContaining('HostUser'), findsOneWidget);

      // Leave the room
      await tester.tap(find.byIcon(Icons.call_end));
      await tester.pumpAndSettle();

      // Confirmation dialog
      expect(find.text('Leave Room?'), findsOneWidget);
      when(mockRoomViewModel.leaveRoom(any)).thenAnswer((_) async {});
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      verify(mockRoomViewModel.leaveRoom(any)).called(1);
    });

    testWidgets('T4: Cannot join a room that is already full', (tester) async {
      when(mockRoomViewModel.joinRoom(any, any)).thenAnswer((_) async => false);

      await tester.pumpWidget(buildSessionsPage());
      await tester.pump();

      // Navigate to JoinRoomPage
      await tester.tap(find.text('Join Room'));
      await tester.pumpAndSettle();

      // Verify JoinRoomPage is visible
      expect(find.text('Input room code manually:'), findsOneWidget);

      // Enter room code of a full room
      await tester.enterText(find.byType(TextField), 'paris');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // Verify joinRoom was called
      verify(mockRoomViewModel.joinRoom('paris', any)).called(1);
      expect(find.text('Conversation'), findsNothing);
      expect(find.text('Input room code manually:'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Error snackbar should be visible
      expect(find.textContaining('is already full'), findsOneWidget);
    });

    testWidgets(
        'T5: Live transcript — speaking indicator and translated transcript',
        (tester) async {
      const hostUser = User(
        userId: 'host-1',
        username: 'Alice',
        language: Languages.german,
        ltToken: 'host-token',
        allowRecording: true,
        ttsVolume: 80,
      );

      final connectedRoom = RoomData(
        roomCode: RoomCodes.paris,
        host: hostUser,
        guest: testUser,
        status: RoomStatus.connected,
      );

      // Set portrait size so portrait header with speaking indicator is shown
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // --- T5.1: Partner is speaking — indicator should be visible ---
      when(mockRoomViewModel.currentRoom).thenReturn(connectedRoom);
      when(mockConversationViewModel.isPartnerSpeaking).thenReturn(true);

      await tester.pumpWidget(
        buildWithProviders(
          const ConversationPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        ),
      );
      await tester.pump();

      // Verify ConversationPage is active
      expect(find.text('Conversation'), findsOneWidget);

      // Speaking indicator with loading circle and message should be visible
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('is speaking...'), findsOneWidget);
      expect(find.textContaining('Alice'), findsWidgets);

      // --- T5.2: Partner finished speaking — transcript appears ---
      when(mockConversationViewModel.isPartnerSpeaking).thenReturn(false);
      when(mockConversationViewModel.transcript)
          .thenReturn(['Partner: Good morning, this is a translation test.']);

      // Rebuild with updated mock state
      await tester.pumpWidget(
        buildWithProviders(
          const ConversationPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        ),
      );
      await tester.pump();

      // Speaking indicator should NOT be visible anymore
      expect(find.textContaining('is speaking...'), findsNothing);

      // The translated transcript should be displayed
      expect(
        find.textContaining('Good morning, this is a translation test.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.translate), findsOneWidget);
      expect(find.textContaining('Alice:'), findsWidgets);
      expect(find.text('Start speaking...'), findsNothing);
    });

    testWidgets(
        'T7: Recording features — save, list, delete, export and playback',
        (tester) async {
      late MockRecordingViewModel mockRecordingViewModel;
      mockRecordingViewModel = MockRecordingViewModel();

      // --- T7.1: Leaving session saves recording ---
      const hostUser = User(
        userId: 'host-1',
        username: 'Alice',
        language: Languages.german,
        ltToken: 'host-token',
        allowRecording: true,
        ttsVolume: 80,
      );

      final connectedRoom = RoomData(
        roomCode: RoomCodes.paris,
        host: hostUser,
        guest: testUser,
        status: RoomStatus.connected,
      );

      when(mockRoomViewModel.currentRoom).thenReturn(connectedRoom);
      when(mockConversationViewModel.isTranslationActive).thenReturn(true);
      when(mockConversationViewModel.isRecording).thenReturn(true);
      when(mockConversationViewModel.transcript)
          .thenReturn(['You: Hello', 'Partner: Hallo']);

      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        buildWithProviders(
          const ConversationPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        ),
      );
      await tester.pump();

      // Verify active conversation with transcript
      expect(find.text('Conversation'), findsOneWidget);
      expect(find.textContaining('Hello'), findsOneWidget);
      expect(find.textContaining('Hallo'), findsOneWidget);

      // Verify recording indicator is shown
      expect(find.byIcon(Icons.fiber_manual_record), findsOneWidget);

      // Leave the room
      await tester.tap(find.byIcon(Icons.call_end));
      await tester.pumpAndSettle();
      expect(find.text('Leave Room?'), findsOneWidget);
      when(mockRoomViewModel.leaveRoom(any)).thenAnswer((_) async {
        when(mockRoomViewModel.currentRoom).thenReturn(null);
      });
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify leaveRoom was called — this triggers stopConversation
      // which saves the transcript and audio as a Recording
      verify(mockRoomViewModel.leaveRoom(any)).called(1);

      // Reset to default test view size for the remaining sub-tests
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();

      // Flush the previous widget tree to avoid stale state in integration tests
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      // --- T7.2: History tab shows recordings with favourites sorted first ---
      final favRecording = Recording(
        id: 'r1',
        title: 'Important Chat',
        partnerName: 'Lukas',
        startTime: DateTime(2026, 3, 8, 10, 0),
        endTime: DateTime(2026, 3, 8, 10, 30),
        isFavourite: true,
        transcript: 'You: Hello\nPartner: Hallo',
        audioFilePath: '',
      );

      final recentRecording = Recording(
        id: 'r2',
        title: 'Recent Talk',
        partnerName: 'Bob',
        startTime: DateTime(2026, 3, 10, 14, 0),
        endTime: DateTime(2026, 3, 10, 14, 45),
        isFavourite: false,
        transcript: 'You: Hi\nPartner: Hey',
        audioFilePath: '',
      );

      final olderRecording = Recording(
        id: 'r3',
        title: 'Old Conversation',
        partnerName: 'Carol',
        startTime: DateTime(2026, 3, 5, 9, 0),
        endTime: DateTime(2026, 3, 5, 9, 15),
        isFavourite: false,
        transcript: 'You: Morning',
        audioFilePath: '',
      );

      // Return recordings unsorted — the view sorts them
      when(mockRecordingViewModel.recordings)
          .thenReturn([olderRecording, favRecording, recentRecording]);

      await tester.pumpWidget(
        buildWithProviders(
          const RecordingsListPage(),
          recordingViewModel: mockRecordingViewModel,
          settingsViewModel: mockSettingsViewModel,
        ),
      );
      await tester.pumpAndSettle();

      // Verify all recordings are displayed
      expect(find.text('Important Chat'), findsOneWidget);
      expect(find.text('Recent Talk'), findsOneWidget);
      expect(find.text('Old Conversation'), findsOneWidget);
      expect(find.byIcon(Icons.star), findsOneWidget);

      // Verify sort order: favourite first, then newest date first
      final favCenter =
          tester.getCenter(find.text('Important Chat')); // favourite
      final recentCenter =
          tester.getCenter(find.text('Recent Talk')); // newer non-fav
      final olderCenter =
          tester.getCenter(find.text('Old Conversation')); // older non-fav

      // Favourite should be above all non-favourites
      expect(favCenter.dy, lessThan(recentCenter.dy));
      expect(favCenter.dy, lessThan(olderCenter.dy));
      expect(recentCenter.dy, lessThan(olderCenter.dy));

      // --- T7.3: Selecting and deleting a recording removes it ---
      final recordingToDelete = Recording(
        id: 'r-del',
        title: 'Chat to delete',
        partnerName: 'Alice',
        startTime: DateTime(2026, 3, 10, 14, 0),
        endTime: DateTime(2026, 3, 10, 14, 30),
        isFavourite: false,
        transcript: 'You: Hello',
        audioFilePath: '',
      );

      when(mockRecordingViewModel.recordings).thenReturn([recordingToDelete]);

      // Open the recording detail page (AppBar more_vert has no clipping issues)
      await tester.pumpWidget(
        buildWithProviders(
          RecordingPage(recording: recordingToDelete),
          recordingViewModel: mockRecordingViewModel,
        ),
      );
      await tester.pumpAndSettle();

      // Verify recording page is shown
      expect(find.text('Chat to delete'), findsOneWidget);

      // Tap the more options button in the AppBar
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();

      // Verify bottom sheet with options is shown
      expect(find.text('Delete'), findsOneWidget);

      // Tap Delete
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      // Confirmation dialog should appear
      expect(find.text('Confirm Deletion'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      // Verify deleteRecording was called
      verify(mockRecordingViewModel.deleteRecording('r-del')).called(1);

      // --- T7.4: Export recording calls exportRecording on ViewModel ---
      final recordingToExport = Recording(
        id: 'r-exp',
        title: 'Chat to export',
        partnerName: 'Alice',
        startTime: DateTime(2026, 3, 10, 14, 0),
        endTime: DateTime(2026, 3, 10, 14, 30),
        isFavourite: false,
        transcript: 'You: Hello\nPartner: Hallo',
        audioFilePath: '/path/to/audio.wav',
      );

      when(mockRecordingViewModel.recordings).thenReturn([recordingToExport]);

      // Open the recording detail page
      await tester.pumpWidget(
        buildWithProviders(
          RecordingPage(recording: recordingToExport),
          recordingViewModel: mockRecordingViewModel,
        ),
      );
      await tester.pumpAndSettle();

      // Tap the more options button in the AppBar
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();

      // Tap Export
      expect(find.text('Export'), findsOneWidget);
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();

      // Verify exportRecording was called with the recording
      verify(mockRecordingViewModel.exportRecording(recordingToExport))
          .called(1);

      // --- T7.5: Opening recording shows play button and transcript ---
      final recordingToPlay = Recording(
        id: 'rec-1',
        title: 'Conversation with Alice',
        partnerName: 'Alice',
        startTime: DateTime(2026, 3, 10, 14, 0),
        endTime: DateTime(2026, 3, 10, 14, 30),
        isFavourite: false,
        transcript: 'You: Hello world\nPartner: Guten Tag',
        audioFilePath: '',
      );

      when(mockRecordingViewModel.recordings).thenReturn([recordingToPlay]);

      // Build RecordingPage directly (as if user tapped on a recording)
      await tester.pumpWidget(
        buildWithProviders(
          RecordingPage(recording: recordingToPlay),
          recordingViewModel: mockRecordingViewModel,
        ),
      );
      await tester.pump();

      expect(find.text('Conversation with Alice'), findsOneWidget);
      expect(find.text('Partner: Alice'), findsOneWidget);
      expect(find.text('Transcript'), findsOneWidget);

      // Verify transcript content is displayed
      expect(find.textContaining('Hello world'), findsOneWidget);
      expect(find.textContaining('Guten Tag'), findsOneWidget);
      expect(find.byIcon(Icons.mic), findsWidgets);
      expect(find.byIcon(Icons.translate), findsOneWidget);
    });

    testWidgets('T8: Language selection — save setting, own ASR and partner MT',
        (tester) async {
      // --- T8.1: User selects a language in settings and system saves it ---
      const englishUser = User(
        userId: 'user-1',
        username: 'TestUser',
        language: Languages.english,
        ltToken: 'token-123',
        allowRecording: true,
        ttsVolume: 80,
      );
      when(mockSettingsViewModel.user).thenReturn(englishUser);

      // Build SettingsPage via navigation push so Navigator.pop() in
      // _saveSettings works correctly (SettingsPage cannot be home:)
      await tester.pumpWidget(
        MaterialApp(
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsViewModel>.value(
                value: mockSettingsViewModel,
              ),
            ],
            child: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ChangeNotifierProvider<SettingsViewModel>.value(
                          value: mockSettingsViewModel,
                          child: const SettingsPage(),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open Settings'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.byIcon(Icons.language_outlined), findsOneWidget);

      // Type "German" into the language autocomplete field
      final languageField =
          find.widgetWithIcon(TextFormField, Icons.language_outlined);
      expect(languageField, findsOneWidget);
      await tester.enterText(languageField, 'German');
      await tester.pump();

      // Select "German" from the dropdown options
      await tester.pump(const Duration(milliseconds: 300));
      final germanOption = find.text('German').last;
      await tester.tap(germanOption);
      await tester.pumpAndSettle();

      // Scroll down to Save Changes button and tap it
      await tester.scrollUntilVisible(
        find.text('Save Changes'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      // Verify updateSettings was called with a User that has German language
      final captured =
          verify(mockSettingsViewModel.updateSettings(captureAny)).captured;
      expect(captured.length, 1);
      final savedUser = captured.first as User;
      expect(savedUser.language, Languages.german);

      // --- T8.2: User speaks and system shows own ASR in conversation ---
      const germanUser = User(
        userId: 'user-1',
        username: 'TestUser',
        language: Languages.german,
        ltToken: 'token-123',
        allowRecording: true,
        ttsVolume: 80,
      );

      const partnerUser = User(
        userId: 'partner-1',
        username: 'Alice',
        language: Languages.french,
        ltToken: 'partner-token',
        allowRecording: true,
        ttsVolume: 80,
      );

      final connectedRoom = RoomData(
        roomCode: RoomCodes.paris,
        host: germanUser,
        guest: partnerUser,
        status: RoomStatus.connected,
      );

      when(mockSettingsViewModel.user).thenReturn(germanUser);
      when(mockRoomViewModel.currentRoom).thenReturn(connectedRoom);
      when(mockConversationViewModel.isTranslationActive).thenReturn(true);
      when(mockConversationViewModel.translationStatus)
          .thenReturn(TranslatorStatus.translating);

      // Simulate: user spoke German and the ASR recognized it
      when(mockConversationViewModel.transcript).thenReturn([
        'You: Guten Morgen, das ist ein Übersetzungstest.',
      ]);

      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        buildWithProviders(
          const ConversationPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        ),
      );
      await tester.pump();

      // Verify ConversationPage is active
      expect(find.text('Conversation'), findsOneWidget);

      // Own ASR should be displayed with microphone icon
      expect(
        find.textContaining('Guten Morgen, das ist ein Übersetzungstest.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.mic), findsWidgets);

      // The user's language (German) is displayed in the header
      expect(find.text('(${Languages.german.name})'), findsOneWidget);

      // The partner's language (French) is displayed
      expect(find.text('(${Languages.french.name})'), findsOneWidget);

      // Translation is active
      expect(
        find.text(TranslatorStatus.translating.displayName),
        findsOneWidget,
      );

      // --- T8.3: Partner speaks and user receives translated text ---
      // Partner finished speaking — the MT result in the user's language (German)
      // is now available in the transcript
      when(mockConversationViewModel.isPartnerSpeaking).thenReturn(false);
      when(mockConversationViewModel.transcript).thenReturn([
        'Partner: Guten Morgen, das ist ein Übersetzungstest.',
      ]);

      // Rebuild with updated mock state
      await tester.pumpWidget(
        buildWithProviders(
          const ConversationPage(),
          roomViewModel: mockRoomViewModel,
          settingsViewModel: mockSettingsViewModel,
          conversationViewModel: mockConversationViewModel,
          gestureViewModel: mockGestureViewModel,
          voiceCommandViewModel: mockVoiceCommandViewModel,
        ),
      );
      await tester.pump();

      // The translated MT text from the partner should be visible
      expect(
        find.textContaining('Guten Morgen, das ist ein Übersetzungstest.'),
        findsOneWidget,
      );

      expect(find.byIcon(Icons.translate), findsOneWidget);
      expect(find.textContaining('Alice:'), findsWidgets);
      expect(find.textContaining('is speaking...'), findsNothing);

      // User's own language header should be visible, confirming the
      // language selection is applied throughout the conversation
      expect(find.text('(${Languages.german.name})'), findsOneWidget);
    });

    testWidgets('T11: User enters name in settings and system saves it',
        (tester) async {
      when(mockSettingsViewModel.user).thenReturn(testUser);

      // Build SettingsPage via navigation push so Navigator.pop() in
      // _saveSettings works correctly
      await tester.pumpWidget(
        MaterialApp(
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsViewModel>.value(
                value: mockSettingsViewModel,
              ),
            ],
            child: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ChangeNotifierProvider<SettingsViewModel>.value(
                          value: mockSettingsViewModel,
                          child: const SettingsPage(),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open Settings'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();

      // Verify Settings page is showing with the current username
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Profile Settings'), findsOneWidget);
      expect(find.text('TestUser'), findsOneWidget);

      // Find the username text field and clear it, then enter a new name
      final usernameField =
          find.widgetWithIcon(TextField, Icons.person_outline);
      expect(usernameField, findsOneWidget);
      await tester.enterText(usernameField, 'NewUsername');
      await tester.pump();

      // Verify the new name is displayed in the field
      expect(find.text('NewUsername'), findsOneWidget);

      // Scroll down to Save Changes button and tap it
      await tester.scrollUntilVisible(
        find.text('Save Changes'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      // Verify updateSettings was called with the new username
      final captured =
          verify(mockSettingsViewModel.updateSettings(captureAny)).captured;
      expect(captured.length, 1);
      final savedUser = captured.first as User;
      expect(savedUser.username, 'NewUsername');
    });
  });
}
