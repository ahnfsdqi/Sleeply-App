import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/app_settings.dart';
import '../models/sleep_schedule.dart';
import '../utils/sleep_validators.dart';

class NotificationService {
  NotificationService();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const int _reminderNotifId = 1001;
  static const int _wakeAlarmNotifId = 1002;
  static const int _snoozeAlarmNotifId = 1003;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const webSettings = WebInitializationSettings();

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      web: webSettings,
    );

    try {
      await _plugin.initialize(settings: initSettings);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
      }
      _initialized = true;
    } catch (e) {
      debugPrint('Inisialisasi notifikasi lokal dilewati: $e');
    }
  }

  NotificationDetails _details({bool isAlarm = false}) {
    final android = AndroidNotificationDetails(
      isAlarm ? 'sleeply_wake_alarm' : 'sleeply_bedtime_reminder',
      isAlarm ? 'Alarm Bangun Sleeply' : 'Pengingat Tidur Sleeply',
      channelDescription: isAlarm
          ? 'Notifikasi alarm saat sesi Sleep Lock berakhir.'
          : 'Pengingat otomatis sebelum jadwal Sleep Lock dimulai.',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: isAlarm,
    );
    const darwin = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return NotificationDetails(android: android, iOS: darwin);
  }

  Future<void> showBedtimeReminderNow(int reminderMinutes) async {
    await initialize();
    try {
      await _plugin.show(
        id: _reminderNotifId,
        title: 'Pengingat Tidur Sleeply ($reminderMinutes mnt lagi)',
        body:
            'Waktu tidur segera dimulai. iTunes Music pilihanmu siap menemani dan layar akan terkunci otomatis.',
        notificationDetails: _details(),
      );
    } catch (_) {}
  }

  Future<void> syncScheduleNotifications({
    required SleepSchedule? activeSchedule,
    required AppSettings settings,
  }) async {
    await initialize();
    try {
      await _plugin.cancel(id: _reminderNotifId);
      await _plugin.cancel(id: _wakeAlarmNotifId);

      if (activeSchedule == null || !settings.notifications) return;

      final bedMins = SleepValidators.parseMinutesOfDay(activeSchedule.bedtime);
      final wakeMins =
          SleepValidators.parseMinutesOfDay(activeSchedule.waketime);
      if (bedMins == null || wakeMins == null) return;

      final now = tz.TZDateTime.now(tz.local);

      var reminderTarget = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        bedMins ~/ 60,
        bedMins % 60,
      ).subtract(Duration(minutes: settings.reminderMinutes));

      if (!reminderTarget.isAfter(now)) {
        reminderTarget = reminderTarget.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        id: _reminderNotifId,
        title: 'Persiapan Tidur: ${activeSchedule.label}',
        body:
            'Sleep Lock aktif ${settings.reminderMinutes} menit lagi (${activeSchedule.bedtime}).',
        scheduledDate: reminderTarget,
        notificationDetails: _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );

      if (settings.wakeAlarmEnabled) {
        var wakeTarget = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          wakeMins ~/ 60,
          wakeMins % 60,
        );
        if (!wakeTarget.isAfter(now)) {
          wakeTarget = wakeTarget.add(const Duration(days: 1));
        }

        await _plugin.zonedSchedule(
          id: _wakeAlarmNotifId,
          title: 'Alarm Bangun Sleeply (${activeSchedule.waketime})',
          body:
              'Waktunya bangun! Tunda ${settings.snoozeMinutes} mnt, Ulang ${settings.repeatLabel}.',
          scheduledDate: wakeTarget,
          notificationDetails: _details(isAlarm: true),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    } catch (e) {
      debugPrint('Penjadwalan notifikasi dilewati pada platform ini: $e');
    }
  }

  Future<void> scheduleSnoozeAlarm(int snoozeMinutes) async {
    await initialize();
    try {
      final target = tz.TZDateTime.now(tz.local)
          .add(Duration(minutes: snoozeMinutes));
      await _plugin.zonedSchedule(
        id: _snoozeAlarmNotifId,
        title: 'Alarm Tunda Sleeply',
        body: 'Waktu tunda $snoozeMinutes menit selesai. Waktunya bangun!',
        scheduledDate: target,
        notificationDetails: _details(isAlarm: true),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {}
  }

  Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}
