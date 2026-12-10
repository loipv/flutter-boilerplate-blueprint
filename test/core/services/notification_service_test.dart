import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:blueprint_app/core/services/notification_service.dart';

class MockNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

void main() {
  late MockNotificationsPlugin plugin;
  late NotificationService service;

  setUpAll(() {
    tz.initializeTimeZones();
    registerFallbackValue(tz.TZDateTime.utc(2026));
    registerFallbackValue(const NotificationDetails());
    registerFallbackValue(AndroidScheduleMode.exactAllowWhileIdle);
  });

  setUp(() {
    tz.setLocalLocation(tz.UTC);
    SharedPreferences.setMockInitialValues({});
    plugin = MockNotificationsPlugin();
    service = NotificationService(plugin: plugin);
    when(() => plugin.cancel(id: any(named: 'id'))).thenAnswer((_) async {});
    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        payload: any(named: 'payload'),
        matchDateTimeComponents: any(named: 'matchDateTimeComponents'),
      ),
    ).thenAnswer((_) async {});
  });

  Future<void> scheduleAt(TimeOfDay time) => service.scheduleDailyNotification(
    time: time,
    title: 'Title',
    body: 'Body',
    channelName: 'Daily',
    channelDescription: 'Daily reminder',
  );

  Map<Symbol, Object?> lastScheduleArgs() {
    final call = verify(
      () => plugin.zonedSchedule(
        id: captureAny(named: 'id'),
        scheduledDate: captureAny(named: 'scheduledDate'),
        notificationDetails: captureAny(named: 'notificationDetails'),
        androidScheduleMode: captureAny(named: 'androidScheduleMode'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        payload: captureAny(named: 'payload'),
        matchDateTimeComponents: captureAny(named: 'matchDateTimeComponents'),
      ),
    );
    final args = call.captured;
    return {
      #id: args[args.length - 6],
      #scheduledDate: args[args.length - 5],
      #details: args[args.length - 4],
      #mode: args[args.length - 3],
      #payload: args[args.length - 2],
      #match: args[args.length - 1],
    };
  }

  group('NotificationService.scheduleDailyNotification', () {
    test(
      'Given a time, When scheduled, Then the daily reminder repeats at that time on the reminder channel',
      () async {
        await scheduleAt(const TimeOfDay(hour: 8, minute: 30));

        verify(() => plugin.cancel(id: 1001)).called(1);
        final args = lastScheduleArgs();
        expect(args[#id], 1001);
        final date = args[#scheduledDate]! as tz.TZDateTime;
        expect((date.hour, date.minute), (8, 30));
        expect(date.isAfter(tz.TZDateTime.now(tz.local)), isTrue);
        final android = (args[#details]! as NotificationDetails).android!;
        expect(android.channelId, 'daily_reminder_channel');
        expect(android.channelName, 'Daily');
        expect(android.importance, Importance.max);
        expect(args[#mode], AndroidScheduleMode.exactAllowWhileIdle);
        expect(args[#match], DateTimeComponents.time);
        expect(args[#payload], 'daily_reminder');
      },
    );

    test(
      'Given a time, When scheduled, Then the hour and minute are saved for timezone rescheduling',
      () async {
        await scheduleAt(const TimeOfDay(hour: 21, minute: 5));

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt(NotificationService.kNotificationHour), 21);
        expect(prefs.getInt(NotificationService.kNotificationMinute), 5);
      },
    );

    test(
      'Given exact alarms are not permitted, When scheduled, Then it falls back to an inexact alarm',
      () async {
        when(
          () => plugin.zonedSchedule(
            id: any(named: 'id'),
            scheduledDate: any(named: 'scheduledDate'),
            notificationDetails: any(named: 'notificationDetails'),
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            title: any(named: 'title'),
            body: any(named: 'body'),
            payload: any(named: 'payload'),
            matchDateTimeComponents: any(named: 'matchDateTimeComponents'),
          ),
        ).thenThrow(PlatformException(code: 'exact_alarms_not_permitted'));

        await scheduleAt(const TimeOfDay(hour: 8, minute: 30));

        expect(
          lastScheduleArgs()[#mode],
          AndroidScheduleMode.inexactAllowWhileIdle,
        );
      },
    );
  });

  test(
    'Given a scheduled reminder, When cancelDailyNotification is called, Then the reminder id is cancelled',
    () async {
      await service.cancelDailyNotification();

      verify(() => plugin.cancel(id: 1001)).called(1);
    },
  );
}
