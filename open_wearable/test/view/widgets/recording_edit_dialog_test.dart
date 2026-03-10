import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/recording_edit_dialog.dart';

import '../../test_helper.dart';
import '../../test_helper.mocks.dart';

void main() {
  group('showRecordingOptions', () {
    late MockRecordingViewModel mockRecordingViewModel;

    final testRecording = Recording(
      id: 'rec-1',
      title: 'My Recording',
      partnerName: 'Alice',
      startTime: DateTime(2026, 3, 10, 14, 0),
      endTime: DateTime(2026, 3, 10, 14, 30),
      isFavourite: false,
      transcript: 'Hello',
      audioFilePath: '',
    );

    final favouriteRecording = Recording(
      id: 'rec-2',
      title: 'Favourite Recording',
      partnerName: 'Bob',
      startTime: DateTime(2026, 3, 10, 10, 0),
      endTime: DateTime(2026, 3, 10, 10, 15),
      isFavourite: true,
      transcript: 'Hi',
      audioFilePath: '',
    );

    setUp(() {
      mockRecordingViewModel = MockRecordingViewModel();
    });

    /// Helper: builds a Scaffold with a button that opens showRecordingOptions.
    Widget buildTestWidget(Recording recording) {
      return buildWithProviders(
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showRecordingOptions(context, recording),
              child: const Text('Open Options'),
            ),
          ),
        ),
        recordingViewModel: mockRecordingViewModel,
      );
    }

    /// Helper: taps the button and waits for the bottom sheet to appear.
    Future<void> openOptionsSheet(WidgetTester tester, Recording rec) async {
      await tester.pumpWidget(buildTestWidget(rec));
      await tester.tap(find.text('Open Options'));
      await tester.pumpAndSettle();
    }

    group('Bottom sheet content', () {
      testWidgets('shows all four option tiles', (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        expect(find.text('Rename'), findsOneWidget);
        expect(find.text('Add to favourites'), findsOneWidget);
        expect(find.text('Export'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
      });

      testWidgets('shows correct icons for each option',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        expect(find.byIcon(Icons.edit), findsOneWidget);
        expect(find.byIcon(Icons.star_border), findsOneWidget);
        expect(find.byIcon(Icons.share), findsOneWidget);
        expect(find.byIcon(Icons.delete), findsOneWidget);
      });

      testWidgets('shows Unfavourite text for favourite recording',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, favouriteRecording);

        expect(find.text('Unfavourite'), findsOneWidget);
        expect(find.text('Add to favourites'), findsNothing);
      });

      testWidgets('shows filled star icon for favourite recording',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, favouriteRecording);

        expect(find.byIcon(Icons.star), findsOneWidget);
        expect(find.byIcon(Icons.star_border), findsNothing);
      });
    });

    group('Toggle favourite', () {
      testWidgets('calls toggleFavourite on tap', (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Add to favourites'));
        await tester.pumpAndSettle();

        verify(mockRecordingViewModel.toggleFavourite('rec-1')).called(1);
      });

      testWidgets('closes bottom sheet after toggling',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Add to favourites'));
        await tester.pumpAndSettle();

        // Bottom sheet should be closed
        expect(find.text('Rename'), findsNothing);
      });
    });

    group('Export', () {
      testWidgets('calls exportRecording on tap', (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Export'));
        await tester.pumpAndSettle();

        verify(mockRecordingViewModel.exportRecording(testRecording)).called(1);
      });

      testWidgets('closes bottom sheet after export',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Export'));
        await tester.pumpAndSettle();

        expect(find.text('Rename'), findsNothing);
      });
    });

    group('Rename dialog', () {
      testWidgets('opens rename dialog on Rename tap',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();

        expect(find.text('Rename Recording'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
      });

      testWidgets('pre-fills text field with current title',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();

        expect(find.text('My Recording'), findsOneWidget);
      });

      testWidgets('Cancel closes dialog without renaming',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(find.text('Rename Recording'), findsNothing);
        verifyNever(mockRecordingViewModel.renameRecording(any, any));
      });

      testWidgets('Save calls renameRecording with new title',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();

        // Clear and enter new title
        await tester.enterText(find.byType(TextField), 'New Title');
        await tester.pump();

        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        verify(mockRecordingViewModel.renameRecording('rec-1', 'New Title'))
            .called(1);
      });

      testWidgets('Save closes the dialog', (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        expect(find.text('Rename Recording'), findsNothing);
      });
    });

    group('Delete', () {
      testWidgets('opens confirmation dialog for non-favourite recording',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(find.text('Confirm Deletion'), findsOneWidget);
        expect(
          find.textContaining('Are you sure you want to delete'),
          findsOneWidget,
        );
      });

      testWidgets('confirmation dialog shows recording title',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(find.textContaining('My Recording'), findsOneWidget);
      });

      testWidgets('Cancel in delete dialog does not delete',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        verifyNever(mockRecordingViewModel.deleteRecording(any));
      });

      testWidgets('Confirm delete calls deleteRecording',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, testRecording);

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        // Tap the red "Delete" button in the confirmation dialog
        await tester.tap(find.widgetWithText(TextButton, 'Delete'));
        await tester.pumpAndSettle();

        verify(mockRecordingViewModel.deleteRecording('rec-1')).called(1);
      });

      testWidgets('shows snackbar when trying to delete favourite',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, favouriteRecording);

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        // No confirmation dialog — snackbar instead
        expect(find.text('Confirm Deletion'), findsNothing);
        expect(
          find.text('Cannot delete a favourite recording.'),
          findsOneWidget,
        );
      });

      testWidgets('does not call deleteRecording for favourite',
          (WidgetTester tester) async {
        await openOptionsSheet(tester, favouriteRecording);

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        verifyNever(mockRecordingViewModel.deleteRecording(any));
      });
    });
  });
}
