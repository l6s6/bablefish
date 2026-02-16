import 'package:flutter/material.dart';
import 'package:open_wearable/apps/bablefish/model/languages.dart';
import 'package:open_wearable/apps/bablefish/model/user.dart';
import 'package:open_wearable/apps/bablefish/view/widgets/button_custom.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/settings_view_model.dart';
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
  late final TextEditingController _ltTokenController;
  late Languages _selectedLanguage;
  late double _currentVolume;
  late bool _allowRecording;

  // Layout constants
  static const double _kPageHorizontalPadding = 24.0;
  static const double _kPageVerticalPadding = 16.0;
  static const double _kSmallGap = 16.0;
  static const double _kMediumGap = 20.0;
  static const double _kLargeGap = 30.0;

  // Volume slider constants
  static const double _kVolumeMin = 0.0;
  static const double _kVolumeMax = 100.0;
  static const int _kVolumeDivisions = 100;

  // String manipulation constants
  static const int _kFirstCharIndex = 0;
  static const int _kSecondCharIndex = 1;

  static const int _kMaxUsernameLength = 20;
  @override
  void initState() {
    super.initState();
    // Load initial values from the ViewModel without listening to changes
    final settingsViewModel = context.read<SettingsViewModel>();
    final user = settingsViewModel.user;

    _usernameController = TextEditingController(
      text: user.username,
    );
    _ltTokenController = TextEditingController(text: user.ltToken);
    _selectedLanguage = user.language;
    _currentVolume = user.ttsVolume.toDouble();
    _allowRecording = user.allowRecording;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _ltTokenController.dispose();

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
      username: _usernameController.text.trim() == ''
          ? settingsViewModel.user.username
          : _usernameController.text.trim(),
      language: _selectedLanguage,
      ltToken: _ltTokenController.text.trim(),
      ttsVolume: _currentVolume.round(),
      userId: settingsViewModel.user.userId,
      allowRecording: _allowRecording,
    );

    // Update settings via the ViewModel, which handles persistence
    settingsViewModel.updateSettings(newSettings);
    Navigator.of(context).pop();
  }

  /// Converts language enum to display-friendly string (capitalized).
  String _displayLanguage(Languages language) {
    return language.name[_kFirstCharIndex].toUpperCase() +
        language.name.substring(_kSecondCharIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: _kPageHorizontalPadding,
          vertical: _kPageVerticalPadding,
        ),
        child: Column(
          children: [
            // Profile Settings Section
            Text(
              'Profile Settings',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: _kMediumGap),
            // Username input field
            TextField(
              controller: _usernameController,
              maxLength: _kMaxUsernameLength,
              maxLines: 1,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
                counterText: '', // Hide character counter to save space
              ),
            ),
            const SizedBox(height: _kLargeGap),

            // Language Section
            Text(
              'Language',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: _kMediumGap),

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
            const SizedBox(height: _kLargeGap),

            // Language Section
            Text(
              'LT Token',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: _kMediumGap),
            // LT Token input field
            TextField(
              controller: _ltTokenController,
              decoration: const InputDecoration(
                labelText: 'LT Token',
                prefixIcon: Icon(Icons.token),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: _kLargeGap),

            // Audio Settings Section
            Text(
              'Audio Settings',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: _kSmallGap),
            // TTS Volume slider (0-100)
            Row(
              children: [
                const Icon(Icons.volume_down),
                Expanded(
                  child: Slider(
                    value: _currentVolume,
                    min: _kVolumeMin,
                    max: _kVolumeMax,
                    divisions: _kVolumeDivisions,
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
            const SizedBox(height: _kLargeGap),

            // Recording Settings Section
            Text(
              'Recording',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: _kSmallGap),
            // Allow Recording toggle
            SwitchListTile(
              title: const Text('Allow Recording'),
              subtitle: const Text(
                'Save conversation recordings after each session',
              ),
              value: _allowRecording,
              onChanged: (bool value) {
                setState(() {
                  _allowRecording = value;
                });
              },
              secondary: const Icon(Icons.mic),
            ),
            const SizedBox(height: _kLargeGap),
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
