import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/recording.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/recording_view_model.dart';
import 'package:provider/provider.dart';

/// Shows a modal bottom sheet with options for managing a recording.
///
/// Displays a list of actions: rename, toggle favorite, export, and delete.
/// Each action triggers its respective dialog or view model method.
void showRecordingOptions(BuildContext context, Recording recording) {
  final viewModel = context.read<RecordingViewModel>();

  showModalBottomSheet(
    context: context,
    builder: (BuildContext bottomSheetContext) {
      return SafeArea(
        child: Wrap(
          children: <Widget>[
            // Rename option
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Rename'),
              onTap: () {
                Navigator.pop(bottomSheetContext);
                _showRenameDialog(context, recording, viewModel);
              },
            ),
            // Toggle favorite option
            ListTile(
              leading: recording.isFavourite
                  ? const Icon(Icons.star, color: Colors.amber)
                  : const Icon(Icons.star_border),
              title: Text(
                recording.isFavourite ? 'Unfavourite' : 'Add to favourites',
              ),
              onTap: () {
                viewModel.toggleFavourite(recording.id);
                Navigator.pop(bottomSheetContext);
              },
            ),
            // Export option
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('Export'),
              onTap: () {
                viewModel.exportRecording(recording);
                Navigator.pop(bottomSheetContext);
              },
            ),
            // Delete option (styled in red to indicate danger)
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(bottomSheetContext);
                if (!recording.isFavourite) {
                  _showDeleteConfirmationDialog(context, recording, viewModel);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Cannot delete a favourite recording.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
            ),
          ],
        ),
      );
    },
  );
}

/// Shows a dialog to rename a recording.
///
/// Displays a text field pre-filled with the current recording title.
/// On save, updates the recording title via the view model.
void _showRenameDialog(
  BuildContext context,
  Recording recording,
  RecordingViewModel viewModel,
) {
  final TextEditingController textController =
      TextEditingController(text: recording.title);

  showDialog(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('Rename Recording'),
        content: TextField(
          controller: textController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Enter new title'),
        ),
        actions: <Widget>[
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(dialogContext),
          ),
          TextButton(
            child: const Text('Save'),
            onPressed: () {
              viewModel.renameRecording(recording.id, textController.text);
              Navigator.pop(dialogContext);
            },
          ),
        ],
      );
    },
  );
}

/// Shows a confirmation dialog before deleting a recording.
///
/// Warns the user that deletion is irreversible. On confirmation:
/// - Closes the alert dialog
/// - Closes the RecordingPage if currently open
/// - Deletes the recording via the view model
void _showDeleteConfirmationDialog(
  BuildContext context,
  Recording recording,
  RecordingViewModel viewModel,
) {
  showDialog(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('Confirm Deletion'),
        content: Text(
          'Are you sure you want to delete "${recording.title}"? This action cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(dialogContext),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
            onPressed: () {
              // Close the alert dialog
              Navigator.pop(dialogContext);
              // Check if the current route is the RecordingPage and close it if so
              if (ModalRoute.of(context)?.settings.name == 'RecordingPage') {
                Navigator.pop(context);
              }
              viewModel.deleteRecording(recording.id);
            },
          ),
        ],
      );
    },
  );
}
