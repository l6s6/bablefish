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

  // Layout constants
  static const double _kPageHorizontalPadding = 24.0;
  static const double _kPageVerticalPadding = 16.0;
  static const double _kSmallGap = 16.0;
  static const double _kMediumGap = 24.0;
  static const double _kLargeGap = 40.0;
  static const double _kBottomGap = 100.0;
  static const double _kInfoTabTitleFontSize = 18.0;
  static const double _kInfoTabBodyFontSize = 14.0;

  // Volume slider constants
  static const double _kVolumeMin = 0.0;
  static const double _kVolumeMax = 100.0;
  static const int _kVolumeDivisions = 100;

  // String manipulation constants
  static const int _kFirstCharIndex = 0;
  static const int _kSecondCharIndex = 1;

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
      username: _usernameController.text,
      language: _selectedLanguage,
      ltToken: _ltTokenController.text,
      ttsVolume: _currentVolume.round(),
      userId: settingsViewModel.user.userId,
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

  /// Shows a comprehensive tutorial dialog explaining app features and usage.
  void _showTutorialDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.school),
              const Text('App Tutorial'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Settings Section
                _buildTutorialSection(
                  icon: Icons.settings,
                  title: 'Settings',
                  content: [
                    '• Username: Your display name in conversations',
                    '• Language: Your preferred conversation language',
                    '• LT Token: Authentication token for translation service',
                    '• Audio Volume: TTS (Text-to-Speech) output volume (0-100)',
                  ],
                ),
                const SizedBox(height: _kMediumGap),

                // Voice Commands Section
                _buildTutorialSection(
                  icon: Icons.mic,
                  title: 'Voice Commands',
                  content: [
                    '• Single click earable button to activate voice commands',
                    '• Wait for the activation sound before speaking',
                    '• Say "Create Room" to start a new conversation',
                    '• Say "Join Room" to enter an existing room',
                    '• After "Join Room", wait for second tone and say the room code',
                  ],
                ),
                const SizedBox(height: _kMediumGap),

                // Session Controls Section
                _buildTutorialSection(
                  icon: Icons.headset,
                  title: 'Session Controls',
                  content: [
                    '• Double-click earable button to leave current room',
                    '• Works only when you\'re in an active conversation',
                    '• Single-click activates voice commands when not in session',
                  ],
                ),
                const SizedBox(height: _kMediumGap),

                // Room Codes Section
                _buildTutorialSection(
                  icon: Icons.location_city,
                  title: 'Room Codes',
                  content: [
                    '• European cities: Amsterdam, Berlin, London, Paris, Rome...',
                    '• American cities: New York, Toronto, Washington...',
                    '• Asian cities: Tokyo, Beijing, Seoul...',
                    '• Other cities: Cairo, Sydney...',
                  ],
                ),
                const SizedBox(height: _kMediumGap),

                // Quick Start Section
                _buildTutorialSection(
                  icon: Icons.play_arrow,
                  title: 'Quick Start Guide',
                  content: [
                    '1. Set up your username and language in settings',
                    '2. Single-click earable → say "Create Room"',
                    '3. Share room code with partner',
                    '4. Partner: Single-click → "Join Room" → say code',
                    '5. Start conversation with real-time translation!',
                    '6. Double-click earable to leave when done',
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Got it!',
                style: TextStyle(color: Colors.black),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Helper method to build consistent tutorial sections.
  Widget _buildTutorialSection({
    required IconData icon,
    required String title,
    required List<String> content,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: _kInfoTabTitleFontSize),
            Text(
              title,
              style: const TextStyle(
                fontSize: _kInfoTabTitleFontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        ...content.map(
          (item) => Padding(
            padding: const EdgeInsets.only(left: _kMediumGap),
            child: Text(
              item,
              style: const TextStyle(fontSize: _kInfoTabBodyFontSize),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info),
            onPressed: _showTutorialDialog,
          ),
        ],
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
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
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
            const SizedBox(height: _kBottomGap),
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
