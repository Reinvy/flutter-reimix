import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

/// Singleton notification service shared across the entire app.
///
/// Call [NotificationService.instance.init()] once from the main shell,
/// then call helper methods anywhere in the app without reinitialising.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init({bool requestPermission = false}) async {
    if (_initialized) return;
    _initialized = true;

    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(android: android, iOS: iosSettings);
      await _plugin.initialize(settings: settings);

      if (requestPermission) {
        await requestNotificationPermission();
      }
    } catch (_) {
      // Safe no-op in headless/test environments where platform channels are absent.
      _initialized = false;
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      if (Platform.isAndroid) {
        final status = await Permission.notification.request();
        return status.isGranted;
      } else if (Platform.isIOS) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: false, sound: true);
        return granted ?? false;
      }
    } catch (_) {}
    return false;
  }

  /// Shows a notification when the sleep timer ends.
  Future<void> showSleepTimerEnded({
    String title = 'Reimix',
    String body = 'Sleep timer ended',
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'reimix_sleep_timer',
        'Sleep Timer',
        channelDescription: 'Notifies when the sleep timer ends',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );
      const iosDetails = DarwinNotificationDetails(presentAlert: true, presentSound: true);
      const details = NotificationDetails(android: androidDetails, iOS: iosDetails);
      await _plugin.show(id: 1, title: title, body: body, notificationDetails: details);
    } catch (_) {}
  }

  /// Shows a download complete notification for [title].
  Future<void> showDownloadComplete(
    String title, {
    String heading = 'Download Complete',
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'reimix_downloads',
        'Downloads',
        channelDescription: 'Notifies when a song download completes',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );
      const iosDetails = DarwinNotificationDetails(presentAlert: true, presentSound: false);
      const details = NotificationDetails(android: androidDetails, iOS: iosDetails);
      await _plugin.show(id: 2, title: heading, body: title, notificationDetails: details);
    } catch (_) {}
  }

  /// Shows a Pomodoro session notification.
  Future<void> showPomodoroEvent({
    required String title,
    required String body,
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'reimix_pomodoro',
        'Pomodoro Focus',
        channelDescription: 'Notifies when a focus or break session ends',
        importance: Importance.high,
        priority: Priority.high,
      );
      const iosDetails = DarwinNotificationDetails(presentAlert: true, presentSound: true);
      const details = NotificationDetails(android: androidDetails, iOS: iosDetails);
      await _plugin.show(id: 3, title: title, body: body, notificationDetails: details);
    } catch (_) {}
  }
}
