import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

/// Android system notification channel definitions & dispatch helper.
class NotificationChannels {
  NotificationChannels._();

  static const String messagesId = 'cn_messages';
  static const String alertsId = 'cn_alerts';
  static const String communityId = 'cn_community';
  static const String updatesId = 'cn_updates';

  static const int updateProgressNotifId = 9001;
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  void Function(String payload)? onTapPayload;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initialize({void Function(String payload)? onTap}) async {
    onTapPayload = onTap;
    if (!_isAndroid || _initialized) return;

    const androidInit = AndroidInitializationSettings('ic_stat_neighbors');
    const settings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          onTapPayload?.call(payload);
        }
      },
    );

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          NotificationChannels.messagesId,
          'Messages',
          description: 'Direct messages from neighbors in your colony',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          NotificationChannels.alertsId,
          'Safety Alerts',
          description: 'Urgent neighborhood and emergency safety warnings',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          NotificationChannels.communityId,
          'Community Updates',
          description: 'New posts, marketplace listings, events, and resources',
          importance: Importance.defaultImportance,
          playSound: true,
          showBadge: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          NotificationChannels.updatesId,
          'App Updates & Downloads',
          description: 'In-app update downloads and installation readiness',
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
          showBadge: false,
        ),
      );
    }

    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (!_isAndroid) return false;
    final status = await Permission.notification.status;
    if (status.isGranted) return true;
    final result = await Permission.notification.request();
    return result.isGranted;
  }

  Future<bool> isPermissionGranted() async {
    if (!_isAndroid) return false;
    return (await Permission.notification.status).isGranted;
  }

  Future<void> openSystemSettings() async {
    if (!_isAndroid) return;
    await openAppSettings();
  }

  Future<void> showMessage({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          NotificationChannels.messagesId,
          'Messages',
          channelDescription: 'Direct messages from neighbors in your colony',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_neighbors',
          category: AndroidNotificationCategory.message,
        ),
      ),
    );
  }

  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          NotificationChannels.alertsId,
          'Safety Alerts',
          channelDescription: 'Urgent neighborhood and emergency safety warnings',
          importance: Importance.max,
          priority: Priority.max,
          icon: 'ic_stat_neighbors',
          category: AndroidNotificationCategory.alarm,
        ),
      ),
    );
  }

  Future<void> showCommunity({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          NotificationChannels.communityId,
          'Community Updates',
          channelDescription:
              'New posts, marketplace listings, events, and resources',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: 'ic_stat_neighbors',
        ),
      ),
    );
  }

  Future<void> showUpdateProgress({
    required int percent,
    required String subtitle,
    bool indeterminate = false,
  }) async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.show(
      id: NotificationChannels.updateProgressNotifId,
      title: 'Downloading Connecting Neighbors update',
      body: subtitle,
      payload: 'update_progress',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          NotificationChannels.updatesId,
          'App Updates & Downloads',
          channelDescription: 'In-app update downloads and installation readiness',
          importance: Importance.low,
          priority: Priority.low,
          onlyAlertOnce: true,
          ongoing: true,
          autoCancel: false,
          showProgress: true,
          maxProgress: 100,
          progress: percent.clamp(0, 100),
          indeterminate: indeterminate,
          icon: 'ic_stat_neighbors',
        ),
      ),
    );
  }

  Future<void> showUpdateReady({
    required String version,
    required String filePath,
  }) async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.show(
      id: NotificationChannels.updateProgressNotifId,
      title: 'Update v$version ready to install',
      body: 'Tap to install Connecting Neighbors v$version.',
      payload: 'install_update:$filePath',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          NotificationChannels.updatesId,
          'App Updates & Downloads',
          channelDescription: 'In-app update downloads and installation readiness',
          importance: Importance.high,
          priority: Priority.high,
          ongoing: false,
          autoCancel: true,
          icon: 'ic_stat_neighbors',
        ),
      ),
    );
  }

  Future<void> showUpdateFailed(String message) async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.show(
      id: NotificationChannels.updateProgressNotifId,
      title: 'Update download failed',
      body: message,
      payload: '/profile',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          NotificationChannels.updatesId,
          'App Updates & Downloads',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: false,
          autoCancel: true,
          icon: 'ic_stat_neighbors',
        ),
      ),
    );
  }

  Future<void> cancelUpdateNotification() async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.cancel(id: NotificationChannels.updateProgressNotifId);
  }
}

