import 'dart:async';
import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:blueprint_app/core/utils/app_logger.dart';
import 'package:blueprint_app/l10n/generated/app_localizations.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

final notificationTapStreamProvider = StreamProvider<String?>((ref) {
  final service = ref.watch(notificationServiceProvider);
  return service.onNotificationTap;
});

class NotificationService {
  static const _log = AppLogger('NotificationService');
  static const _dailyNotificationId = 1001;

  // SharedPreferences keys used by the timezone rescheduler.
  static const kLastKnownTimezone = 'last_known_timezone';
  static const kNotificationHour = 'notification_hour';
  static const kNotificationMinute = 'notification_minute';

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _notificationsPlugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _notificationsPlugin;

  bool _isInitialized = false;

  final StreamController<String?> _onNotificationTap =
      StreamController.broadcast();
  Stream<String?> get onNotificationTap => _onNotificationTap.stream;

  Future<void> init() async {
    if (_isInitialized) return;

    tz.initializeTimeZones();
    await refreshTimezone();

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        defaultPresentAlert: true,
        defaultPresentBadge: true,
        defaultPresentSound: true,
      ),
    );

    await _notificationsPlugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        _log.info('Notification tapped: ${response.payload}');
        _onNotificationTap.add(response.payload);
      },
    );

    _isInitialized = true;
  }

  Future<String?> refreshTimezone() async {
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
      _log.info('Timezone set to ${tzInfo.identifier}');
      return tzInfo.identifier;
    } catch (e) {
      _log.warning('Timezone refresh failed: $e');
      tz.setLocalLocation(tz.UTC);
      return null;
    }
  }

  Future<void> scheduleDailyNotification({
    required TimeOfDay time,
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
    String payload = 'daily_reminder',
  }) async {
    try {
      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        time.hour,
        time.minute,
      );

      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      await _notificationsPlugin.cancel(id: _dailyNotificationId);

      Future<void> schedule(AndroidScheduleMode mode) =>
          _notificationsPlugin.zonedSchedule(
            id: _dailyNotificationId,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'daily_reminder_channel',
                channelName,
                channelDescription: channelDescription,
                importance: Importance.max,
                priority: Priority.high,
                // Re-apply name/description when the language changes.
                channelAction: AndroidNotificationChannelAction.update,
              ),
              iOS: const DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
              ),
            ),
            androidScheduleMode: mode,
            matchDateTimeComponents: DateTimeComponents.time,
            payload: payload,
          );

      try {
        await schedule(AndroidScheduleMode.exactAllowWhileIdle);
      } on PlatformException catch (e) {
        if (e.code == 'exact_alarms_not_permitted') {
          _log.warning('Exact alarms not permitted; falling back to inexact');
          await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
        } else {
          rethrow;
        }
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kNotificationHour, time.hour);
      await prefs.setInt(kNotificationMinute, time.minute);
      _log.info('Scheduled daily notification for $scheduledDate');
    } catch (e, st) {
      _log.error('Failed to schedule notification', error: e, stackTrace: st);
    }
  }

  Future<void> rescheduleIfTimezoneChanged(
    SharedPreferences prefs,
    AppLocalizations l10n,
  ) async {
    tz.initializeTimeZones();

    if (!_isInitialized) {
      await _notificationsPlugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );
      _isInitialized = true;
    }

    String currentTz;
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      currentTz = tzInfo.identifier;
    } catch (e) {
      _log.warning('Could not read device timezone: $e');
      return;
    }

    tz.setLocalLocation(tz.getLocation(currentTz));

    final cachedTz = prefs.getString(kLastKnownTimezone);
    if (currentTz == cachedTz) return;

    await prefs.setString(kLastKnownTimezone, currentTz);

    final hour = prefs.getInt(kNotificationHour);
    final minute = prefs.getInt(kNotificationMinute);
    if (hour == null || minute == null) return;

    await scheduleDailyNotification(
      time: TimeOfDay(hour: hour, minute: minute),
      title: l10n.notificationsDailyTitle,
      body: l10n.notificationsDailyBody,
      channelName: l10n.notificationsChannelName,
      channelDescription: l10n.notificationsChannelDescription,
    );
  }

  Future<void> cancelDailyNotification() async {
    await _notificationsPlugin.cancel(id: _dailyNotificationId);
  }

  Future<void> cancelAll() async {
    await _notificationsPlugin.cancelAll();
  }

  Future<bool?> requestPermissions() async {
    if (Platform.isAndroid) {
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestExactAlarmsPermission();
      return android?.requestNotificationsPermission();
    }

    if (Platform.isIOS) {
      final ios = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return ios?.requestPermissions(alert: true, badge: true, sound: true);
    }

    return false;
  }
}
