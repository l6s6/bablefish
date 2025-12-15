import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:open_earable_flutter/open_earable_flutter.dart' hide logger;
import 'package:open_wearable/apps/bablefish/model/services/recording_storage_service.dart';
import 'package:open_wearable/apps/bablefish/model/services/user_settings_storage_service.dart';
import 'package:open_wearable/apps/bablefish/view_model/recording_view_model.dart';
import 'package:open_wearable/apps/bablefish/view_model/room_view_model.dart';
import 'package:open_wearable/apps/bablefish/view_model/settings_view_model.dart';
import 'package:open_wearable/firebase_options.dart';
import 'package:open_wearable/models/log_file_manager.dart';
import 'package:open_wearable/models/wearable_connector.dart';
import 'package:open_wearable/view_models/sensor_recorder_provider.dart';
import 'package:open_wearable/widgets/global_app_banner_overlay.dart';
import 'package:open_wearable/widgets/home_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/bluetooth_auto_connector.dart';
import 'models/logger.dart';
import 'view_models/app_banner_controller.dart';
import 'view_models/wearables_provider.dart';

// 1) Global navigator key so we can open dialogs from anywhere
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  LogFileManager logFileManager = await LogFileManager.create();
  initOpenWearableLogger(logFileManager.libLogger);
  initLogger(logFileManager.logger);

  // Load UserSettings at startup
  final userSettings = await UserSettingsStorageService().loadSettings();
  final recordingsList = await RecordingStorageService().loadRecordings();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => WearablesProvider()),
        ChangeNotifierProvider(
          create: (context) => FirmwareUpdateRequestProvider(),
        ),
        ChangeNotifierProvider(
          create: (context) => SensorRecorderProvider(),
        ),
        Provider.value(value: WearableConnector()),
        ChangeNotifierProvider(
          create: (context) => AppBannerController(),
        ),
        ChangeNotifierProvider.value(value: logFileManager),
        ChangeNotifierProvider(
          create: (context) => SettingsViewModel(userSettings),
        ),
        ChangeNotifierProvider(
          create: (context) => RecordingViewModel(recordingsList),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              RoomViewModel(context.read<RecordingViewModel>()),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

// 2) Make MyApp stateful so we can subscribe once to provider events
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final StreamSubscription _unsupportedFirmwareSub;
  late final StreamSubscription _wearableEventSub;
  late final BluetoothAutoConnector _autoConnector;
  late final Future<SharedPreferences> _prefsFuture;

  @override
  void initState() {
    super.initState();
    _prefsFuture = SharedPreferences.getInstance();
    WidgetsBinding.instance.addObserver(this);

    // Read provider without listening, allowed in initState with Provider
    final wearablesProvider = context.read<WearablesProvider>();

    _unsupportedFirmwareSub =
        wearablesProvider.unsupportedFirmwareStream.listen((evt) {
      // No async/await here. No widget context usage either.
      final nav = rootNavigatorKey.currentState;
      if (nav == null || !mounted) return;

      // Push a dialog route via NavigatorState (no BuildContext from this widget)
      nav.push(
        DialogRoute<void>(
          context: rootNavigatorKey
              .currentContext!, // from navigator, not this widget
          barrierDismissible: true,
          builder: (_) => PlatformAlertDialog(
            title: const Text('Firmware unsupported'),
            content: getUnsupportedAlertText(evt),
            actions: <Widget>[
              PlatformDialogAction(
                cupertino: (_, __) =>
                    CupertinoDialogActionData(isDefaultAction: true),
                child: const Text('OK'),
                // Close via navigator state; no widget context
                onPressed: () => rootNavigatorKey.currentState?.pop(),
              ),
            ],
          ),
        ),
      );
    });

    final WearableConnector connector = context.read<WearableConnector>();

    final SensorRecorderProvider sensorRecorderProvider =
        context.read<SensorRecorderProvider>();
    _autoConnector = BluetoothAutoConnector(
      navStateGetter: () => rootNavigatorKey.currentState,
      wearableManager: WearableManager(),
      connector: connector,
      prefsFuture: _prefsFuture,
      onWearableConnected: (wearable) {
        wearablesProvider.addWearable(wearable);
        sensorRecorderProvider.addWearable(wearable);
      },
    );

    _wearableEventSub = connector.events.listen((event) {
      if (event is WearableConnectEvent) {
        wearablesProvider.addWearable(event.wearable);
        sensorRecorderProvider.addWearable(event.wearable);
      }
    });

    _autoConnector.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _autoConnector.start();
    } else if (state == AppLifecycleState.paused) {
      _autoConnector.stop();
    }
  }

  Text getUnsupportedAlertText(UnsupportedFirmwareEvent evt) {
    if (evt is FirmwareTooOldEvent) {
      return const Text(
        'The device has a firmware version that is too old and not supported by this app. '
        'Please update the device firmware to ensure all features are working as expected.',
      );
    } else if (evt is FirmwareTooNewEvent) {
      return const Text(
        'The device has a firmware version that is too new and not supported by this app. '
        'Please update the app to ensure all features are working as expected.',
      );
    } else {
      return const Text(
        'The device has a firmware unsupported by this app. '
        'Please update the app and Firmware to the newest version to ensure all features are working as expected.',
      );
    }
  }

  @override
  void dispose() {
    _unsupportedFirmwareSub.cancel();
    _wearableEventSub.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _autoConnector.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue);
    return PlatformProvider(
      settings: PlatformSettingsData(
        iosUsesMaterialWidgets: true,
      ),
      builder: (context) => PlatformTheme(
        materialLightTheme: ThemeData(
          useMaterial3: true,
          colorScheme: colorScheme,
          sliderTheme: SliderThemeData(
            trackHeight: 20,
            inactiveTickMarkColor: Colors.grey[200],
            activeTickMarkColor: Colors.grey[800],
            activeTrackColor: Colors.grey[800],
            inactiveTrackColor: Colors.grey[200],
            thumbColor: Colors.grey[800],
            year2023: false,
            showValueIndicator: ShowValueIndicator.onDrag,
          ),
          cardTheme: const CardThemeData(
            color: Colors.white,
            elevation: 0,
          ),
        ),
        builder: (context) => GlobalAppBannerOverlay(
          child: PlatformApp(
            debugShowCheckedModeBanner: false,
            navigatorKey: rootNavigatorKey,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              DefaultMaterialLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
              DefaultCupertinoLocalizations.delegate,
            ],
            title: 'Open Wearable',
            home: const HeroMode(
              enabled: false, //TODO: Remove this when Hero animations are fixed
              child: HomePage(),
            ),
          ),
        ),
      ),
    );
  }
}
