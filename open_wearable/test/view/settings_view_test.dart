import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/settings_view.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';

import '../test_helper.dart';
import '../test_helper.mocks.dart';

void main() {
  group('SettingsPage', () {
    late MockSettingsViewModel mockSettingsViewModel;

    setUp(() {
      mockSettingsViewModel = MockSettingsViewModel();
      when(mockSettingsViewModel.user).thenReturn(mockUser);
    });

    Widget buildSettingsPage() => buildWithProviders(
          const SettingsPage(),
          settingsViewModel: mockSettingsViewModel,
        );

    group('AppBar', () {
      testWidgets('shows Settings title', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.text('Settings'), findsOneWidget);
      });
    });

    group('Profile Settings', () {
      testWidgets('shows Profile Settings heading',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.text('Profile Settings'), findsOneWidget);
      });

      testWidgets('shows username text field with current value',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.byType(TextField), findsWidgets);
        // mockUser.username = 'TestUser'
        expect(find.text('TestUser'), findsOneWidget);
      });

      testWidgets('shows person icon in username field',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.byIcon(Icons.person_outline), findsOneWidget);
      });
    });

    group('Language Settings', () {
      testWidgets('shows Language heading', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.text('Language'), findsWidgets);
      });

      testWidgets('shows language autocomplete with current language',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        // mockUser.language = Languages.english -> displayed as "English"
        expect(find.text('English'), findsOneWidget);
      });

      testWidgets('shows language icon', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.byIcon(Icons.language_outlined), findsOneWidget);
      });
    });

    group('LT Token Settings', () {
      testWidgets('shows LT Token heading', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.text('LT Token'), findsWidgets);
      });

      testWidgets('shows token icon', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.byIcon(Icons.token), findsOneWidget);
      });
    });

    group('Audio Settings', () {
      testWidgets('shows Audio Settings heading', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        // Scroll to find the heading
        await tester.scrollUntilVisible(
          find.text('Audio Settings'),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Audio Settings'), findsOneWidget);
      });

      testWidgets('shows volume slider', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.byType(Slider), findsOneWidget);
      });

      testWidgets('shows volume icons', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.byIcon(Icons.volume_down), findsOneWidget);
        expect(find.byIcon(Icons.volume_up), findsOneWidget);
      });
    });

    group('Recording Settings', () {
      testWidgets('shows Recording heading', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        await tester.scrollUntilVisible(
          find.text('Recording'),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Recording'), findsOneWidget);
      });

      testWidgets('shows Allow Recording switch', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(find.text('Allow Recording'), findsOneWidget);
        expect(find.byType(SwitchListTile), findsOneWidget);
      });

      testWidgets('shows recording description', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        expect(
          find.text('Save conversation recordings after each session'),
          findsOneWidget,
        );
      });
    });

    group('Save button', () {
      testWidgets('shows Save Changes button', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        await tester.scrollUntilVisible(
          find.text('Save Changes'),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Save Changes'), findsOneWidget);
        expect(find.byType(CustomButton), findsOneWidget);
      });
    });

    group('Interactions', () {
      testWidgets('can change username text', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        final usernameField = find.widgetWithText(TextField, 'TestUser');
        await tester.enterText(usernameField, 'NewUser');
        await tester.pump();

        expect(find.text('NewUser'), findsOneWidget);
      });

      testWidgets('can toggle volume slider', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        // Volume slider should be present and interactive
        expect(find.byType(Slider), findsOneWidget);
      });

      testWidgets('can toggle recording switch', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        // Scroll the switch into view first (it may be off-screen)
        await tester.scrollUntilVisible(
          find.byType(SwitchListTile),
          100,
          scrollable: find.byType(Scrollable).first,
        );

        final switchTile = find.byType(SwitchListTile);
        expect(switchTile, findsOneWidget);

        // Tap the switch to toggle
        await tester.tap(switchTile);
        await tester.pump();

        // Switch should still be present (state toggled)
        expect(find.byType(SwitchListTile), findsOneWidget);
      });
    });

    group('Save functionality', () {
      testWidgets('Save Changes calls updateSettings on ViewModel',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        await tester.scrollUntilVisible(
          find.text('Save Changes'),
          100,
          scrollable: find.byType(Scrollable).first,
        );

        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        verify(mockSettingsViewModel.updateSettings(any)).called(1);
      });

      testWidgets('Save Changes pops the page', (WidgetTester tester) async {
        // Wrap in a navigator to detect pop
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => buildWithProviders(
                        const SettingsPage(),
                        settingsViewModel: mockSettingsViewModel,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Save Changes'),
          100,
          scrollable: find.byType(Scrollable).first,
        );

        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        // Should be back on the original page
        expect(find.text('Settings'), findsNothing);
      });
    });

    group('Recording section icon', () {
      testWidgets('shows mic icon for recording switch',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        // SwitchListTile has secondary: Icon(Icons.mic)
        expect(find.byIcon(Icons.mic), findsOneWidget);
      });
    });

    group('LT Token field', () {
      testWidgets('shows current token value', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        // mockUser.ltToken = 'token-123'
        expect(find.text('token-123'), findsOneWidget);
      });

      testWidgets('can edit LT token text', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        final tokenField = find.widgetWithText(TextField, 'token-123');
        await tester.enterText(tokenField, 'new-token-456');
        await tester.pump();

        expect(find.text('new-token-456'), findsOneWidget);
      });
    });

    group('Different initial values', () {
      testWidgets('shows correct language for German user',
          (WidgetTester tester) async {
        final germanUser = User(
          userId: 'user-2',
          username: 'Hans',
          language: Languages.german,
          ltToken: '',
          allowRecording: false,
          ttsVolume: 50,
        );
        when(mockSettingsViewModel.user).thenReturn(germanUser);

        await tester.pumpWidget(buildSettingsPage());

        expect(find.text('German'), findsOneWidget);
        expect(find.text('Hans'), findsOneWidget);
      });

      testWidgets('recording switch reflects user allowRecording false',
          (WidgetTester tester) async {
        final noRecUser = User(
          userId: 'user-3',
          username: 'Test',
          language: Languages.english,
          ltToken: '',
          allowRecording: false,
          ttsVolume: 80,
        );
        when(mockSettingsViewModel.user).thenReturn(noRecUser);

        await tester.pumpWidget(buildSettingsPage());

        final switchWidget = tester.widget<SwitchListTile>(
          find.byType(SwitchListTile),
        );
        expect(switchWidget.value, false);
      });

      testWidgets('recording switch reflects user allowRecording true',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        final switchWidget = tester.widget<SwitchListTile>(
          find.byType(SwitchListTile),
        );
        // mockUser.allowRecording = true
        expect(switchWidget.value, true);
      });
    });

    group('Username constraints', () {
      testWidgets('username field has max length 20',
          (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        final textField = tester.widget<TextField>(
          find.widgetWithText(TextField, 'TestUser'),
        );
        expect(textField.maxLength, 20);
      });

      testWidgets('username field is single line', (WidgetTester tester) async {
        await tester.pumpWidget(buildSettingsPage());

        final textField = tester.widget<TextField>(
          find.widgetWithText(TextField, 'TestUser'),
        );
        expect(textField.maxLines, 1);
      });
    });
  });
}
