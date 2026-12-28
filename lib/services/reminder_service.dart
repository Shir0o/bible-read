import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    as fln;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../l10n/l10n.dart';

class ReminderService {
  static final ReminderService _instance = ReminderService._internal();

  factory ReminderService() => _instance;

  ReminderService._internal();

  static const int _notificationId = 1001;
  static const String _prefEnabled = 'daily_reminder_enabled';
  static const String _prefHour = 'daily_reminder_hour';
  static const String _prefMinute = 'daily_reminder_minute';

  final fln.FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      fln.FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init({
    required void Function(fln.NotificationResponse)?
        onDidReceiveNotificationResponse,
  }) async {
    if (_initialized) return;

    tz.initializeTimeZones();
    final timeZoneInfo = await FlutterTimezone.getLocalTimezone();
    final String timeZoneName = timeZoneInfo.identifier;
    tz.setLocalLocation(tz.getLocation(timeZoneName));

    const fln.AndroidInitializationSettings initializationSettingsAndroid =
        fln.AndroidInitializationSettings('@mipmap/ic_launcher');

    const fln.DarwinInitializationSettings initializationSettingsDarwin =
        fln.DarwinInitializationSettings();

    const fln.InitializationSettings initializationSettings =
        fln.InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: onDidReceiveNotificationResponse,
    );

    _initialized = true;
  }

  Future<void> scheduleDailyReminder(TimeOfDay time) async {
    // Browsers cannot schedule notifications; the plugin throws there.
    if (kIsWeb) return;
    final l10n = deviceL10n();
    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: _notificationId,
      title: l10n.reminderServiceNotificationTitle,
      body: l10n.reminderServiceNotificationBody,
      scheduledDate: _nextInstance(time),
      notificationDetails: fln.NotificationDetails(
        android: fln.AndroidNotificationDetails(
          'daily_reminder_channel',
          l10n.reminderServiceChannelName,
          channelDescription: l10n.reminderServiceChannelDescription,
          importance: fln.Importance.max,
          priority: fln.Priority.high,
        ),
        iOS: const fln.DarwinNotificationDetails(),
      ),
      androidScheduleMode: fln.AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: fln.DateTimeComponents.time,
    );
  }

  tz.TZDateTime _nextInstance(TimeOfDay time) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate = tz.TZDateTime(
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
    return scheduledDate;
  }

  Future<void> cancelReminder() async {
    await flutterLocalNotificationsPlugin.cancel(id: _notificationId);
  }

  Future<void> saveSettings(bool enabled, TimeOfDay time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnabled, enabled);
    await prefs.setInt(_prefHour, time.hour);
    await prefs.setInt(_prefMinute, time.minute);

    if (enabled) {
      await scheduleDailyReminder(time);
    } else {
      await cancelReminder();
    }
  }

  Future<Map<String, dynamic>> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_prefEnabled) ?? false;
    final hour = prefs.getInt(_prefHour) ?? 7; // Default 7 AM
    final minute = prefs.getInt(_prefMinute) ?? 0;
    return {'enabled': enabled, 'time': TimeOfDay(hour: hour, minute: minute)};
  }
}
