// lib/apps/bablefish/view/recording_options_helper.dart

import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/recording_model.dart';
import 'package:open_wearable/apps/bablefish/view_model/recording_view_model.dart';
import 'package:provider/provider.dart';

void showRecordingOptions(BuildContext context, Recording recording) {
  final viewModel = context.read<RecordingViewModel>();

  showModalBottomSheet(
    context: context,
    builder: (BuildContext bottomSheetContext) {
      return SafeArea(
        child: Wrap(
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Rename'),
              onTap: () {
                Navigator.pop(bottomSheetContext); // Schließe das Bottom Sheet
                _showRenameDialog(context, recording, viewModel);
              },
            ),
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
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('Export'),
              onTap: () {
                viewModel.exportRecording(recording);
                Navigator.pop(bottomSheetContext);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(bottomSheetContext);
                _showDeleteConfirmationDialog(context, recording, viewModel);
              },
            ),
          ],
        ),
      );
    },
  );
}

/// Privater Helper-Dialog für die Umbenennung.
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

/// Privater Helper-Dialog zur Bestätigung des Löschens.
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
              // Schließe den Alert-Dialog und die potentielle Detail-Seite
              Navigator.pop(dialogContext); // Schließt den Alert
              // Prüfen, ob die aktuelle Route die RecordingPage ist und ggf. schließen
              if (ModalRoute.of(context)?.settings.name == 'RecordingPage') {
                Navigator.pop(context); // Schließt die RecordingPage
              }
              viewModel.deleteRecording(recording.id);
            },
          ),
        ],
      );
    },
  );
}
