import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// Centralized foreground task manager for all app services
/// Handles initialization, lifecycle, and configuration of foreground tasks
class ForegroundTaskService {
  static final ForegroundTaskService _instance = ForegroundTaskService._internal();
  factory ForegroundTaskService() => _instance;
  ForegroundTaskService._internal();

  bool _isInitialized = false;
  bool _isServiceActive = false;

  /// Initialize the foreground task system (call once in main.dart)
  static void initializeCommunicationPort() {
    debugPrint('🚀 ForegroundTaskService: Initializing communication port...');
    FlutterForegroundTask.initCommunicationPort();
    debugPrint('✅ ForegroundTaskService: Communication port initialized');
  }

  /// Initialize foreground task configuration
  Future<void> initialize() async {
    if (_isInitialized) {
      debugPrint('ℹ️ ForegroundTaskService: Already initialized');
      return;
    }

    debugPrint('🔧 ForegroundTaskService: Starting initialization...');

    try {
      await _requestNotificationPermission();
      await _configureTask();
      _isInitialized = true;

      debugPrint('✅ ForegroundTaskService: Initialized successfully');
    } catch (e) {
      debugPrint('❌ ForegroundTaskService: Initialization failed: $e');
      rethrow;
    }
  }

  /// Start foreground service with custom configuration
  Future<bool> startService({
    required String title,
    required String description,
    List<NotificationButton>? buttons,
    int serviceId = 256,
  }) async {
    debugPrint('🚀 ForegroundTaskService: Starting service...');

    if (!_isInitialized) {
      debugPrint('🔧 ForegroundTaskService: Not initialized, initializing now...');
      await initialize();
    }

    if (_isServiceActive) {
      debugPrint('⚠️ ForegroundTaskService: Service already active');
      return true;
    }

    // Check if service is already running
    if (await FlutterForegroundTask.isRunningService) {
      debugPrint('ℹ️ ForegroundTaskService: Service already running');
      _isServiceActive = true;
      return true;
    }

    try {
      debugPrint('📞 ForegroundTaskService: Calling FlutterForegroundTask.startService...');

      await FlutterForegroundTask.startService(
        serviceId: serviceId,
        notificationTitle: title,
        notificationText: description,
        notificationButtons: buttons ?? [
          const NotificationButton(id: 'stop', text: 'Stop'),
        ],
        callback: startCallback,
      );

      debugPrint('⏳ ForegroundTaskService: Waiting for service to start...');
      await Future.delayed(const Duration(milliseconds: 1000)); // Increased delay

      // Verify service started
      final isRunning = await FlutterForegroundTask.isRunningService;
      debugPrint('🔍 ForegroundTaskService: Service running check: $isRunning');

      if (isRunning) {
        _isServiceActive = true;
        debugPrint("✅ ForegroundTaskService: Service started successfully");
        return true;
      } else {
        debugPrint("❌ ForegroundTaskService: Service failed to start (not running after start call)");
        return false;
      }
    } catch (e) {
      debugPrint("❌ ForegroundTaskService: Error starting service: $e");
      debugPrint("❌ ForegroundTaskService: Error type: ${e.runtimeType}");
      return false;
    }
  }

  /// Stop foreground service
  Future<bool> stopService() async {
    if (!_isServiceActive) return true;

    try {
      await FlutterForegroundTask.stopService();

      // Verify service stopped
      final isRunning = await FlutterForegroundTask.isRunningService;
      if (!isRunning) {
        _isServiceActive = false;
        debugPrint("✅ ForegroundTaskManager: Service stopped successfully");
        return true;
      } else {
        debugPrint("⚠️ ForegroundTaskManager: Service could not be stopped");
        return false;
      }
    } catch (e) {
      debugPrint("❌ ForegroundTaskManager: Error stopping service: $e");
      return false;
    }
  }

  /// Update service notification
  Future<void> updateService({
    required String title,
    required String description,
  }) async {
    if (!_isServiceActive) return;

    try {
      FlutterForegroundTask.updateService(
        notificationTitle: title,
        notificationText: description,
      );
    } catch (e) {
      debugPrint("❌ ForegroundTaskManager: Error updating service: $e");
    }
  }

  /// Check if service is currently active
  bool get isServiceActive => _isServiceActive;

  /// Request notification permission (Android 13+)
  Future<void> _requestNotificationPermission() async {
    if (Platform.isAndroid) {
      debugPrint('🔑 ForegroundTaskService: Checking notification permission...');
      final permission = await FlutterForegroundTask.checkNotificationPermission();
      debugPrint('🔑 ForegroundTaskService: Current permission: $permission');

      if (permission != NotificationPermission.granted) {
        debugPrint('🔑 ForegroundTaskService: Requesting notification permission...');
        await FlutterForegroundTask.requestNotificationPermission();
        final newPermission = await FlutterForegroundTask.checkNotificationPermission();
        debugPrint('🔑 ForegroundTaskService: Permission after request: $newPermission');
      } else {
        debugPrint('✅ ForegroundTaskService: Notification permission already granted');
      }
    } else {
      debugPrint('ℹ️ ForegroundTaskService: Not Android, skipping permission request');
    }
  }

  /// Configure foreground task options
  Future<void> _configureTask() async {
    debugPrint('⚙️ ForegroundTaskService: Configuring task options...');

    try {
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'bablefish_services',
          channelName: 'Bablefish Services',
          channelDescription: 'Keeps Bablefish services active in background',
          channelImportance: NotificationChannelImportance.LOW,
          priority: NotificationPriority.LOW,
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(
          showNotification: true,
          playSound: false,
        ),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.repeat(5000),
          autoRunOnBoot: false,
          autoRunOnMyPackageReplaced: false,
          allowWakeLock: true,
          allowWifiLock: true,
        ),
      );

      debugPrint('✅ ForegroundTaskService: Task configuration completed');
    } catch (e) {
      debugPrint('❌ ForegroundTaskService: Configuration failed: $e');
      rethrow;
    }
  }
}

/// Entry point for foreground task - Must be at top level for proper access
@pragma('vm:entry-point')
void startCallback() {
  debugPrint('🚀 startCallback: Initializing TaskHandler...');
  FlutterForegroundTask.setTaskHandler(BablefishTaskHandler());
}

/// Generic task handler for all Bablefish services
class BablefishTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    debugPrint('🚀 BablefishTaskHandler: Foreground task started at $timestamp');
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Update notification with current time
    try {
      FlutterForegroundTask.updateService(
        notificationTitle: '🎤 Bablefish Active',
        notificationText: 'Running since ${timestamp.toString().substring(11, 19)}',
      );
    } catch (e) {
      debugPrint('❌ BablefishTaskHandler: Error in onRepeatEvent: $e');
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTaskRemoved) async {
    debugPrint('🛑 BablefishTaskHandler: Foreground task destroyed at $timestamp (removed: $isTaskRemoved)');
  }

  @override
  void onReceiveData(Object data) {
    debugPrint('📩 BablefishTaskHandler: Received data: $data');
  }

  @override
  void onNotificationButtonPressed(String id) {
    debugPrint('🔘 BablefishTaskHandler: Button pressed: $id');
    if (id == 'stop') {
      try {
        FlutterForegroundTask.stopService();
      } catch (e) {
        debugPrint('❌ BablefishTaskHandler: Error stopping service: $e');
      }
    }
  }

  @override
  void onNotificationPressed() {
    debugPrint('🔔 BablefishTaskHandler: Notification pressed');
    try {
      FlutterForegroundTask.launchApp('/');
    } catch (e) {
      debugPrint('❌ BablefishTaskHandler: Error launching app: $e');
    }
  }

  @override
  void onNotificationDismissed() {
    debugPrint('🚫 BablefishTaskHandler: Notification dismissed');
  }
}
