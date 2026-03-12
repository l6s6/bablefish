import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/bablefish_app.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/services/session/room_service.dart';
import 'package:open_wearable/apps/bablefish/view/bablefish_view.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/gesture_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/room_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/voice_command_view_model.dart';
import 'package:open_wearable/view_models/wearables_provider.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bablefish_app_test.mocks.dart';
import 'test_helper.mocks.dart' as helper_mocks;

/// Manual mock for [RoomService] to avoid Firebase dependency in constructor.
class _MockRoomService extends Mock implements RoomService {}

@GenerateNiceMocks([MockSpec<WearablesProvider>()])
void main() {
  group('BablefishApp', () {
    late MockWearablesProvider mockWearablesProvider;

    setUp(() {
      mockWearablesProvider = MockWearablesProvider();
      when(mockWearablesProvider.wearables).thenReturn([]);
    });

    /// Builds a [BablefishApp] with a real initializer (will hang at Firebase).
    Widget buildBablefishApp() {
      return MaterialApp(
        home: ChangeNotifierProvider<WearablesProvider>.value(
          value: mockWearablesProvider,
          child: const BablefishApp(),
        ),
      );
    }

    /// Builds a [BablefishApp] whose initializer immediately throws [error].
    Widget buildFailingApp(Object error) {
      return MaterialApp(
        home: ChangeNotifierProvider<WearablesProvider>.value(
          value: mockWearablesProvider,
          child: BablefishApp(
            initializerOverride: (_) => Future.error(error),
          ),
        ),
      );
    }

    /// Builds a [BablefishApp] whose initializer succeeds with [providers].
    Widget buildSuccessApp(List<SingleChildWidget> providers) {
      return MaterialApp(
        home: ChangeNotifierProvider<WearablesProvider>.value(
          value: mockWearablesProvider,
          child: BablefishApp(
            initializerOverride: (_) async => providers,
          ),
        ),
      );
    }

    // ─── Loading state ───────────────────────────────────────────────

    group('Loading state', () {
      testWidgets('shows CircularProgressIndicator while initializing',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      });

      testWidgets('shows initializing message while loading',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());
        expect(find.text('Initializing Bablefish...'), findsOneWidget);
      });

      testWidgets('loading view has Column and Center',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());
        expect(find.byType(Center), findsWidgets);
        expect(find.byType(Column), findsOneWidget);
      });

      testWidgets('loading view is wrapped in Scaffold',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());
        expect(find.byType(Scaffold), findsOneWidget);
      });

      testWidgets('loading view has SizedBox spacing',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());
        expect(find.byType(SizedBox), findsWidgets);
      });
    });

    // ─── Widget structure ────────────────────────────────────────────

    group('Widget structure', () {
      testWidgets('BablefishApp is in widget tree',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());
        expect(find.byType(BablefishApp), findsOneWidget);
      });

      testWidgets('BablefishApp is StatefulWidget',
          (WidgetTester tester) async {
        const app = BablefishApp();
        expect(app, isA<StatefulWidget>());
      });

      testWidgets('uses FutureBuilder internally', (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());
        expect(
          find.byType(FutureBuilder<List<SingleChildWidget>>),
          findsOneWidget,
        );
      });

      testWidgets('cached future reused across pumps',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.byType(FutureBuilder<List<SingleChildWidget>>),
          findsOneWidget,
        );
      });
    });

    // ─── Error state (via initializerOverride) ───────────────────────

    group('Error state', () {
      testWidgets('shows error icon when initialization fails',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          buildFailingApp(Exception('Test error')),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.error), findsOneWidget);
      });

      testWidgets('error icon is red with size 64',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          buildFailingApp(Exception('icon test')),
        );
        await tester.pumpAndSettle();

        final icon = tester.widget<Icon>(find.byIcon(Icons.error));
        expect(icon.color, Colors.red);
        expect(icon.size, 64.0);
      });

      testWidgets('shows "Failed to initialize" message with error details',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          buildFailingApp(Exception('my custom error')),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Failed to initialize'), findsOneWidget);
        expect(find.textContaining('my custom error'), findsOneWidget);
      });

      testWidgets('shows Go Back button', (WidgetTester tester) async {
        await tester.pumpWidget(
          buildFailingApp(Exception('err')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Go Back'), findsOneWidget);
        expect(find.byType(ElevatedButton), findsOneWidget);
      });

      testWidgets('Go Back button pops the navigator',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => Navigator.push(
                  ctx,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ChangeNotifierProvider<WearablesProvider>.value(
                      value: mockWearablesProvider,
                      child: BablefishApp(
                        initializerOverride: (_) =>
                            Future.error(Exception('nav')),
                      ),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Go Back'), findsOneWidget);
        await tester.tap(find.text('Go Back'));
        await tester.pumpAndSettle();

        expect(find.text('Open'), findsOneWidget);
        expect(find.text('Go Back'), findsNothing);
      });

      testWidgets('error view has Scaffold and SingleChildScrollView',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          buildFailingApp(Exception('layout')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Scaffold), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsOneWidget);
      });

      testWidgets('error view has Padding widgets',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          buildFailingApp(Exception('padding')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Padding), findsWidgets);
      });

      testWidgets('error message includes FIREBASE_DATABASE_URL text',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          buildFailingApp(
            Exception('FIREBASE_DATABASE_URL not loaded from env'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('FIREBASE_DATABASE_URL'), findsOneWidget);
      });
    });

    // ─── Success state (via initializerOverride) ─────────────────────

    group('Success state', () {
      /// Creates the list of mock providers that BablefishView needs.
      List<SingleChildWidget> mockProviders() {
        final mockGesture = helper_mocks.MockGestureViewModel();
        final mockSettings = helper_mocks.MockSettingsViewModel();
        final mockRoom = helper_mocks.MockRoomViewModel();
        final mockConversation = helper_mocks.MockConversationViewModel();
        final mockVoiceCommand = helper_mocks.MockVoiceCommandViewModel();
        final mockRecording = helper_mocks.MockRecordingViewModel();

        // Stub recording list for RecordingsListPage
        when(mockRecording.recordings).thenReturn([]);

        // Stub user for SessionsPage._isTokenExpired
        when(mockSettings.user).thenReturn(User(
          userId: 'test-id',
          username: 'Test',
          language: Languages.english,
          ltToken: 'token',
          allowRecording: true,
          ttsVolume: 80,
        ));

        return [
          ChangeNotifierProvider<GestureViewModel>.value(value: mockGesture),
          ChangeNotifierProvider<SettingsViewModel>.value(value: mockSettings),
          ChangeNotifierProvider<RoomViewModel>.value(value: mockRoom),
          ChangeNotifierProvider<ConversationViewModel>.value(
              value: mockConversation),
          ChangeNotifierProvider<VoiceCommandViewModel>.value(
              value: mockVoiceCommand),
          ChangeNotifierProvider<RecordingViewModel>.value(
              value: mockRecording),
        ];
      }

      testWidgets(
          'shows BablefishView with MultiProvider after successful init',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSuccessApp(mockProviders()));
        await tester.pump();

        expect(find.byType(BablefishView), findsOneWidget);
        expect(find.byType(MultiProvider), findsWidgets);
      });

      testWidgets('no longer shows loading indicator after initialization',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSuccessApp(mockProviders()));
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsNothing);
      });

      testWidgets('no longer shows initializing text after success',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSuccessApp(mockProviders()));
        await tester.pump();

        expect(find.text('Initializing Bablefish...'), findsNothing);
      });
    });

    // ─── .env load failure (via envLoaderOverride) ────────────────────

    group('Environment loading', () {
      testWidgets(
          'continues initialization when .env load fails and shows error from RoomService',
          (WidgetTester tester) async {
        // Provide a WearablesProvider so context.read works,
        // but let envLoader throw so the catch block (line 162) is covered.
        // Then RoomService() will throw because dotenv is not initialized
        // with the required env vars.
        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<WearablesProvider>.value(
              value: mockWearablesProvider,
              child: BablefishApp(
                envLoaderOverride: () async {
                  throw Exception('Simulated .env load failure');
                },
              ),
            ),
          ),
        );
        // First pump: shows loading
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Let the future complete — it will error at RoomService()
        await tester.pumpAndSettle();

        // Should show error view because RoomService constructor threw
        expect(find.byIcon(Icons.error), findsOneWidget);
        expect(find.textContaining('Failed to initialize'), findsOneWidget);
      });

      testWidgets(
          'shows loading state while real init runs with envLoaderOverride',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<WearablesProvider>.value(
              value: mockWearablesProvider,
              child: BablefishApp(
                envLoaderOverride: () async {
                  // Succeed but don't actually load any env vars
                },
              ),
            ),
          ),
        );
        // Should start with loading view
        expect(find.text('Initializing Bablefish...'), findsOneWidget);

        // Let the future complete — RoomService() will fail since env is empty
        await tester.pumpAndSettle();

        // Should show error since FIREBASE_DATABASE_URL is missing
        expect(find.byIcon(Icons.error), findsOneWidget);
      });
    });

    // ─── didChangeDependencies behavior ──────────────────────────────

    group('didChangeDependencies', () {
      testWidgets('uses initializerOverride branch when provided',
          (WidgetTester tester) async {
        bool initCalled = false;
        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<WearablesProvider>.value(
              value: mockWearablesProvider,
              child: BablefishApp(
                initializerOverride: (_) {
                  initCalled = true;
                  return Future.error(Exception('override'));
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(initCalled, isTrue);
        expect(find.byIcon(Icons.error), findsOneWidget);
      });

      testWidgets('uses real _initializeDependencies when no override provided',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(buildBablefishApp());

        // Only pump once — the real init will be in progress
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Initializing Bablefish...'), findsOneWidget);
      });

      testWidgets('future is cached and not recreated on rebuild',
          (WidgetTester tester) async {
        int callCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<WearablesProvider>.value(
              value: mockWearablesProvider,
              child: BablefishApp(
                initializerOverride: (_) {
                  callCount++;
                  return Future.error(Exception('cached'));
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger a rebuild
        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<WearablesProvider>.value(
              value: mockWearablesProvider,
              child: BablefishApp(
                initializerOverride: (_) {
                  callCount++;
                  return Future.error(Exception('cached'));
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // The initializer should have been called only once (cached)
        expect(callCount, 1);
      });
    });

    // ─── Full initialization path (via roomServiceFactory) ───────────

    group('Full initialization path', () {
      testWidgets(
          'completes full init and shows BablefishView when roomServiceFactory is provided',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<WearablesProvider>.value(
              value: mockWearablesProvider,
              child: BablefishApp(
                envLoaderOverride: () async {
                  // No-op: skip real dotenv loading
                },
                roomServiceFactory: () => _MockRoomService(),
              ),
            ),
          ),
        );

        // Initially shows loading
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Let the full initialization complete
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Should show BablefishView after successful init
        expect(find.byType(BablefishView), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });

      testWidgets('creates all ViewModels and Services during full init',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<WearablesProvider>.value(
              value: mockWearablesProvider,
              child: BablefishApp(
                envLoaderOverride: () async {},
                roomServiceFactory: () => _MockRoomService(),
              ),
            ),
          ),
        );

        // Let initialization complete
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Verify that the providers are available through the widget tree
        expect(find.byType(MultiProvider), findsWidgets);
      });

      testWidgets(
          'full init with env failure still succeeds when roomServiceFactory provided',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<WearablesProvider>.value(
              value: mockWearablesProvider,
              child: BablefishApp(
                envLoaderOverride: () async {
                  throw Exception('env failed');
                },
                roomServiceFactory: () => _MockRoomService(),
              ),
            ),
          ),
        );

        // Let initialization complete (env error is caught, init continues)
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Should still show BablefishView since env failure is non-fatal
        expect(find.byType(BablefishView), findsOneWidget);
      });
    });
  });
}
