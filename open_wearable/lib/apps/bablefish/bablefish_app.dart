import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:open_wearable/apps/bablefish/viewmodel/conversation_view_model.dart';
// Parent app context
import 'package:open_wearable/view_models/wearables_provider.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

// Services
import 'services/audio_hardware/audio_service.dart';
import 'services/audio_hardware/earable_service.dart';
import 'services/audio_hardware/voice_command_service.dart';
import 'services/local_storage/recording_storage_service.dart';
import 'services/local_storage/user_settings_storage_service.dart';
import 'services/session/room_service.dart';
// View
import 'view/bablefish_view.dart';
// ViewModels
import 'viewmodel/gesture_view_model.dart';
import 'viewmodel/recording_view_model.dart';
import 'viewmodel/room_view_model.dart';
import 'viewmodel/settings_view_model.dart';
import 'viewmodel/voice_command_view_model.dart';

/// Signature for the dependency initializer used by [BablefishApp].
typedef DependencyInitializer = Future<List<SingleChildWidget>> Function(
  BuildContext context,
);

/// Entry point for the Bablefish mini-app.
///
/// This widget initializes all services and view models following the MVVM
/// architecture pattern and provides them to the view layer via Provider.
class BablefishApp extends StatefulWidget {
  /// Optional override for the dependency initializer (used in tests).
  @visibleForTesting
  final DependencyInitializer? initializerOverride;

  /// Optional override for the environment loader (used in tests).
  @visibleForTesting
  final Future<void> Function()? envLoaderOverride;

  /// Optional factory for RoomService (used in tests to avoid Firebase).
  @visibleForTesting
  final RoomService Function()? roomServiceFactory;

  const BablefishApp({
    super.key,
    this.initializerOverride,
    this.envLoaderOverride,
    this.roomServiceFactory,
  });

  @override
  State<BablefishApp> createState() => _BablefishAppState();
}

class _BablefishAppState extends State<BablefishApp> {
  // Paths
  static const String _kEnvFilePath = 'lib/apps/bablefish/assets/.env';

  // Spacing
  static const double _kLoadingMessageSpacing = 16.0;
  static const double _kErrorMessageSpacing = 16.0;
  static const double _kErrorButtonSpacing = 16.0;

  // Sizes
  static const double _kErrorIconSize = 64.0;

  // Messages
  static const String _kInitializingMessage = 'Initializing Bablefish...';
  static const String _kInitializationFailedMessage = 'Failed to initialize';
  static const String _kGoBackButtonLabel = 'Go Back';

  /// Cached future so FutureBuilder does not restart on every rebuild.
  Future<List<SingleChildWidget>>? _initFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Only create once; subsequent rebuilds reuse the same future.
    _initFuture ??= widget.initializerOverride != null
        ? widget.initializerOverride!(context)
        : _initializeDependencies(context);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<SingleChildWidget>>(
      future: _initFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingView();
        }

        if (snapshot.hasError) {
          return _buildErrorView(context, snapshot.error!);
        }

        return MultiProvider(
          providers: snapshot.data!,
          child: const BablefishView(),
        );
      },
    );
  }

  /// Builds the loading view displayed during dependency initialization.
  ///
  /// Shows a centered progress indicator with a status message.
  Widget _buildLoadingView() {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: _kLoadingMessageSpacing),
            Text(_kInitializingMessage),
          ],
        ),
      ),
    );
  }

  /// Builds the error view displayed when dependency initialization fails.
  ///
  /// Shows an error icon, the error message, and a button to navigate back.
  Widget _buildErrorView(BuildContext context, Object error) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error,
                color: Colors.red,
                size: _kErrorIconSize,
              ),
              const SizedBox(height: _kErrorMessageSpacing),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: _kErrorMessageSpacing,
                ),
                child: Text(
                  '$_kInitializationFailedMessage: $error',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: _kErrorButtonSpacing),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(_kGoBackButtonLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Initializes all services and view models according to their dependency graph.
  ///
  /// Returns a list of providers ready to be used in MultiProvider.
  Future<List<SingleChildWidget>> _initializeDependencies(
    BuildContext context,
  ) async {
    debugPrint('Initializing Bablefish...');

    // Load environment configuration for external service credentials
    try {
      if (widget.envLoaderOverride != null) {
        await widget.envLoaderOverride!();
      } else {
        await dotenv.load(fileName: _kEnvFilePath);
      }
      debugPrint('Environment loaded');
    } catch (e) {
      debugPrint('.env load failed: $e');
    }

    // Retrieve parent context dependencies
    final wearablesProvider = context.read<WearablesProvider>();

    final userSettingsStorage = UserSettingsStorageService();
    final recordingStorage = RecordingStorageService();

    final earableService = EarableService();
    final audioService = AudioService();

    final voiceCommandService = VoiceCommandService(
      audioService: audioService,
    );

    final roomService = widget.roomServiceFactory != null
        ? widget.roomServiceFactory!()
        : RoomService();

    final user = await userSettingsStorage.loadSettings();

    final settingsViewModel = SettingsViewModel(
      storageService: userSettingsStorage,
      user: user,
    );

    final recordingViewModel =
        RecordingViewModel(storageService: recordingStorage);

    // Prefetch existing recordings
    await recordingViewModel.fetchRecordings();
    debugPrint(
      'Loaded ${recordingViewModel.recordings.length} recordings',
    );

    final conversationViewModel = ConversationViewModel(
      recordingViewModel: recordingViewModel,
    );

    final roomViewModel = RoomViewModel(
      roomService: roomService,
      conversationViewModel: conversationViewModel,
    );

    final voiceCommandViewModel = VoiceCommandViewModel(
      voiceCommandService: voiceCommandService,
      earableService: earableService,
      audioService: audioService,
    );

    final gestureViewModel = GestureViewModel(
      earableService: earableService,
      wearablesProvider: wearablesProvider,
    );

    debugPrint('Bablefish dependencies initialized');

    return [
      // ViewModels (ChangeNotifier-based state management)
      ChangeNotifierProvider.value(value: settingsViewModel),
      ChangeNotifierProvider.value(value: recordingViewModel),
      ChangeNotifierProvider.value(value: conversationViewModel),
      ChangeNotifierProvider.value(value: roomViewModel),
      ChangeNotifierProvider.value(value: voiceCommandViewModel),
      ChangeNotifierProvider.value(value: gestureViewModel),

      // Services (for direct access when needed)
      Provider.value(value: earableService),
      Provider.value(value: voiceCommandService),
      Provider.value(value: audioService),
    ];
  }
}
