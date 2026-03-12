import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/bablefish_app.dart';
import 'package:open_wearable/apps/bablefish/view/bablefish_view.dart';
import 'package:open_wearable/view_models/wearables_provider.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bablefish_app_test.mocks.dart';

@GenerateNiceMocks([MockSpec<WearablesProvider>()])
void main() {
  group('BablefishApp', () {
    late MockWearablesProvider mockWearablesProvider;

    setUp(() {
      mockWearablesProvider = MockWearablesProvider();
      when(mockWearablesProvider.wearables).thenReturn([]);
    });

    /// Wraps BablefishApp with the required WearablesProvider ancestor.
    Widget buildBablefishApp() {
      return MaterialApp(
        home: ChangeNotifierProvider<WearablesProvider>.value(
          value: mockWearablesProvider,
          child: const BablefishApp(),
        ),
      );
    }

    /// Wraps BablefishApp WITHOUT WearablesProvider to trigger an error.
    Widget buildBablefishAppWithoutProvider() {
      return const MaterialApp(
        home: BablefishApp(),
      );
    }

    /// Pumps enough frames to let the async _initializeDependencies complete.
    /// We cannot use pumpAndSettle because CircularProgressIndicator
    /// animates continuously until the Future completes.
    Future<void> pumpUntilInitialized(WidgetTester tester) async {
      for (int i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    group('Loading state', () {
      testWidgets('shows CircularProgressIndicator while initializing',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());
        // Don't settle — stay in loading state

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      });

      testWidgets('shows initializing message while loading',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());

        expect(find.text('Initializing Bablefish...'), findsOneWidget);
      });

      testWidgets('loading view is centered', (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());

        expect(find.byType(Center), findsWidgets);
      });

      testWidgets('loading view is wrapped in Scaffold',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());

        expect(find.byType(Scaffold), findsOneWidget);
      });
    });

    group('Error state', () {
      testWidgets('shows error view when initialization fails',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        // Build without WearablesProvider to trigger ProviderNotFoundException
        await tester.pumpWidget(buildBablefishAppWithoutProvider());
        await pumpUntilInitialized(tester);

        expect(find.byIcon(Icons.error), findsOneWidget);
      });

      testWidgets('shows error icon in red', (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishAppWithoutProvider());
        await pumpUntilInitialized(tester);

        final icon = tester.widget<Icon>(find.byIcon(Icons.error));
        expect(icon.color, Colors.red);
        expect(icon.size, 64.0);
      });

      testWidgets('shows "Failed to initialize" message with error details',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishAppWithoutProvider());
        await pumpUntilInitialized(tester);

        expect(find.textContaining('Failed to initialize'), findsOneWidget);
      });

      testWidgets('shows Go Back button', (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishAppWithoutProvider());
        await pumpUntilInitialized(tester);

        expect(find.text('Go Back'), findsOneWidget);
        expect(find.byType(ElevatedButton), findsOneWidget);
      });

      testWidgets('Go Back button pops the navigator',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        // Wrap in a navigator with a page underneath so pop() works
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const BablefishApp(),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        // Navigate to BablefishApp
        await tester.tap(find.text('Open'));
        await pumpUntilInitialized(tester);

        // Verify error view is shown (no WearablesProvider)
        expect(find.text('Go Back'), findsOneWidget);

        // Tap Go Back
        await tester.tap(find.text('Go Back'));
        await pumpUntilInitialized(tester);

        // Should be back to the first page
        expect(find.text('Open'), findsOneWidget);
        expect(find.text('Go Back'), findsNothing);
      });

      testWidgets('error view is wrapped in Scaffold with centered content',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishAppWithoutProvider());
        await pumpUntilInitialized(tester);

        expect(find.byType(Scaffold), findsOneWidget);
        expect(find.byType(Center), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsOneWidget);
      });
    });

    group('Success state', () {
      testWidgets(
          'shows BablefishView with MultiProvider after successful initialization',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());
        await pumpUntilInitialized(tester);

        // After initialization completes, BablefishView should be rendered
        expect(find.byType(BablefishView), findsOneWidget);
        expect(find.byType(MultiProvider), findsWidgets);
      });

      testWidgets('no longer shows loading indicator after initialization',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());
        await pumpUntilInitialized(tester);

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Initializing Bablefish...'), findsNothing);
      });
    });

    group('Widget structure', () {
      testWidgets('BablefishApp is found in the widget tree',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());

        expect(find.byType(BablefishApp), findsOneWidget);
      });

      testWidgets('BablefishApp is a StatelessWidget',
          (WidgetTester tester) async {
        const app = BablefishApp();
        expect(app, isA<StatelessWidget>());
      });

      testWidgets('uses FutureBuilder internally', (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());

        expect(
          find.byType(FutureBuilder<List<SingleChildWidget>>),
          findsOneWidget,
        );
      });
    });
  });
}
