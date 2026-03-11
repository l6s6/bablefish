import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/bablefish_app.dart';
import 'package:open_wearable/view_models/wearables_provider.dart';
import 'package:provider/provider.dart';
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
    });
  });
}
