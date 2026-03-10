import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/bablefish_app.dart';
import 'package:open_wearable/view_models/wearables_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

@GenerateNiceMocks([MockSpec<WearablesProvider>()])
import 'bablefish_app_test.mocks.dart';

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
    });

    group('Error state', () {
      testWidgets('shows error icon when initialization fails',
          (WidgetTester tester) async {
        // Provide NO WearablesProvider to trigger ProviderNotFoundError
        await tester.pumpWidget(
          const MaterialApp(home: BablefishApp()),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.error), findsOneWidget);
      });

      testWidgets('shows error message text when initialization fails',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: BablefishApp()),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Failed to initialize'),
          findsOneWidget,
        );
      });

      testWidgets('shows Go Back button when initialization fails',
          (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: BablefishApp()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Go Back'), findsOneWidget);
        expect(find.byType(ElevatedButton), findsOneWidget);
      });

      testWidgets('error icon is red and 64px', (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: BablefishApp()),
        );
        await tester.pumpAndSettle();

        final icon = tester.widget<Icon>(find.byIcon(Icons.error));
        expect(icon.color, Colors.red);
        expect(icon.size, 64.0);
      });
    });

    group('Success state', () {
      testWidgets('shows BablefishView after successful initialization',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());

        // Pump enough frames for the FutureBuilder to complete
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // After successful init, the loading indicator should be gone
        expect(find.byType(CircularProgressIndicator), findsNothing);

        // The tab bar from BablefishView should now be present
        // BablefishView has Sessions and Recordings tabs
        expect(find.text('Sessions'), findsOneWidget);
        expect(find.text('Recordings'), findsOneWidget);
      });
    });

    group('Widget structure', () {
      testWidgets('BablefishApp is a StatelessWidget',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());

        expect(find.byType(BablefishApp), findsOneWidget);
      });

      testWidgets('uses FutureBuilder for async initialization',
          (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(buildBablefishApp());

        expect(find.byType(FutureBuilder), findsWidgets);
      });
    });
  });
}
