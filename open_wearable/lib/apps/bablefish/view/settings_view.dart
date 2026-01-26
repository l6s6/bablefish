import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/preferences/settings_view_model.dart';
import 'package:provider/provider.dart';

/// Settings page for configuring user preferences.
///
/// Allows users to customize:
/// - Profile: Username
/// - Language: Preferred conversation language
/// - Audio: TTS (Text-to-Speech) volume level
///
/// Changes are saved to persistent storage via the SettingsViewModel.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _usernameController;
  late Languages _selectedLanguage;
  late double _currentVolume;
  late String _userID;

  @override
  void initState() {
    super.initState();
    // Load initial values from the ViewModel without listening to changes
    final settingsViewModel = context.read<SettingsViewModel>();
    final user = settingsViewModel.user;

    _usernameController = TextEditingController(
      text: user.username,
    );
    _selectedLanguage = user.language;
    _currentVolume = user.ttsVolume.toDouble();
    _userID = user.userId;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  /// Validates and saves the current settings to persistent storage.
  ///
  /// Creates a new User object with updated values and passes it to
  /// the SettingsViewModel. Closes the settings page on success.
  void _saveSettings() {
    final settingsViewModel = context.read<SettingsViewModel>();

    // Create new settings object from the UI controls
    final newSettings = User(
      username: _usernameController.text,
      language: _selectedLanguage,
      ttsVolume: _currentVolume.round(),
      userId: settingsViewModel.user.userId,
    );

    // Update settings via the ViewModel, which handles persistence
    settingsViewModel.updateSettings(newSettings);
    Navigator.of(context).pop();
  }

  /// Converts language enum to display-friendly string (capitalized).
  String _displayLanguage(Languages language) {
    return language.name[0].toUpperCase() + language.name.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
        child: Column(
          children: [
            // Display user ID (for debugging/reference)
            Text(
              "id: $_userID",
              style: TextStyle(color: Colors.grey[400]),
            ),
            const SizedBox(height: 16),
            // Profile Settings Section
            Text(
              'Profile Settings',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            // Username input field
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 40),

            // Language Section
            Text(
              'Language',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),

            // Language selection with autocomplete
            Autocomplete<Languages>(
              displayStringForOption: _displayLanguage,
              initialValue: TextEditingValue(
                text: _displayLanguage(_selectedLanguage),
              ),
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text.isEmpty) {
                  return const Iterable<Languages>.empty();
                }
                // Filter languages based on user input
                return Languages.values.where((Languages option) {
                  return option.name
                      .toLowerCase()
                      .contains(textEditingValue.text.toLowerCase());
                });
              },
              onSelected: (Languages selection) {
                setState(() {
                  _selectedLanguage = selection;
                });
                FocusScope.of(context).unfocus();
              },
              fieldViewBuilder: (
                BuildContext context,
                TextEditingController fieldTextEditingController,
                FocusNode fieldFocusNode,
                VoidCallback onFieldSubmitted,
              ) {
                return TextFormField(
                  controller: fieldTextEditingController,
                  focusNode: fieldFocusNode,
                  decoration: const InputDecoration(
                    labelText: 'Language',
                    prefixIcon: Icon(Icons.language_outlined),
                    border: OutlineInputBorder(),
                  ),
                );
              },
            ),
            const SizedBox(height: 40),

            // Audio Settings Section
            Text(
              'Audio Settings',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            // TTS Volume slider (0-100)
            Row(
              children: [
                const Icon(Icons.volume_down),
                Expanded(
                  child: Slider(
                    value: _currentVolume,
                    min: 0,
                    max: 100,
                    divisions: 100,
                    label: _currentVolume.round().toString(),
                    onChanged: (double value) {
                      setState(() {
                        _currentVolume = value;
                      });
                    },
                  ),
                ),
                const Icon(Icons.volume_up),
              ],
            ),
            const SizedBox(height: 100),
            // Save button
            CustomButton(
              isPrimary: true,
              onPressed: _saveSettings,
              text: 'Save Changes',
            ),
          ],
        ),
      ),
    );
  }
}
