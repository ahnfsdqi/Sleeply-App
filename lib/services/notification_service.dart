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
  bool _notificationsAllowed = false;

  static const int _legacyReminderNotifId = 1001;
  static const int _legacyWakeAlarmNotifId = 1002;
  static const int _snoozeAlarmNotifId = 1003;
  static const int _scheduledIdBase = 20000;
  static const String _scheduledPayloadPrefix = 'sleeply.schedule.';

  /// Format teks pengingat yang sama dengan notifikasi native Android.
  static String bedtimeReminderMessage({
    required int reminderMinutes,
    required String bedtime,
  }) {
    return 'Pengingat Tidur • Sleep Lock akan aktif dalam '
        '$reminderMinutes menit ($bedtime)';
  }

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }

    return _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
  }

  // ============================================================
  // INITIALIZATION & PERMISSIONS
  // ============================================================

  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    } catch (e) {
      debugPrint('Zona waktu Asia/Jakarta tidak tersedia: $e');
      tz.setLocalLocation(tz.UTC);
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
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

      final android = _androidPlugin;
      if (android != null) {
        var allowed = await android.areNotificationsEnabled() ?? false;
        if (!allowed) {
          allowed = await android.requestNotificationsPermission() ?? false;
        }
        _notificationsAllowed = allowed;
      } else {
        _notificationsAllowed = true;
      }

      _initialized = true;
      debugPrint(
        'Sleeply notification initialized. Permission: $_notificationsAllowed',
      );
    } catch (e, stackTrace) {
      _notificationsAllowed = false;
      debugPrint('Gagal menginisialisasi notifikasi Sleeply: $e');
      debugPrintStack(stackTrace: stackTrace);
      // Jangan membuat aplikasi gagal dibuka hanya karena notifikasi gagal.
      _initialized = true;
    }
  }

  Future<bool> requestNotificationPermission() async {
    await initialize();

    final android = _androidPlugin;
    if (android == null) return _notificationsAllowed;

    try {
      final allowed = await android.requestNotificationsPermission();
      _notificationsAllowed = allowed ??
          (await android.areNotificationsEnabled() ?? false);
      return _notificationsAllowed;
    } catch (e) {
      debugPrint('Permintaan izin notifikasi gagal: $e');
      _notificationsAllowed = false;
      return false;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    await initialize();

    final android = _androidPlugin;
    if (android == null) return _notificationsAllowed;

    try {
      _notificationsAllowed =
          await android.areNotificationsEnabled() ?? false;
      return _notificationsAllowed;
    } catch (e) {
      debugPrint('Tidak dapat memeriksa izin notifikasi: $e');
      return false;
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    await initialize();

    final android = _androidPlugin;
    if (android == null) return true;

    try {
      return await android.canScheduleExactNotifications() ?? false;
    } catch (e) {
      debugPrint('Tidak dapat memeriksa izin alarm presisi: $e');
      return false;
    }
  }

  /// Dipanggil dari tombol Simpan pada pengaturan notifikasi, yaitu setelah
  /// pengguna secara sadar memilih untuk mengatur pengingat tidur/alarm.
  Future<bool> requestExactAlarmPermissionIfNeeded() async {
    await initialize();

    final android = _androidPlugin;
    if (android == null) return true;

    try {
      if (await android.canScheduleExactNotifications() ?? false) {
        return true;
      }

      await android.requestExactAlarmsPermission();
      return await android.canScheduleExactNotifications() ?? false;
    } catch (e) {
      debugPrint('Permintaan izin alarm presisi gagal: $e');
      return false;
    }
  }

  // ============================================================
  // NOTIFICATION DETAILS
  // ============================================================

  NotificationDetails _details({bool isAlarm = false}) {
    final android = AndroidNotificationDetails(
      isAlarm ? 'sleeply_wake_alarm' : 'sleeply_bedtime_reminder_v2',
      isAlarm ? 'Alarm Bangun Sleeply' : 'Pengingat Tidur Sleeply',
      channelDescription: isAlarm
          ? 'Pengingat saat waktu bangun atau tunda alarm tiba.'
          : 'Pengingat otomatis sebelum jadwal tidur dimulai.',
      importance: Importance.max,
      priority: Priority.high,
      enableVibration: true,
      enableLights: true,
      playSound: true,
      category: isAlarm ? AndroidNotificationCategory.alarm : null,
    );

    const darwin = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    return NotificationDetails(
      android: android,
      iOS: darwin,
    );
  }

  // ============================================================
  // SCHEDULE NOTIFICATIONS
  // ============================================================

  /// Menjadwalkan pengingat untuk seluruh jadwal aktif dan hari yang dipilih.
  /// Notifikasi disimpan oleh Android sehingga tetap dapat muncul saat aplikasi
  /// berada di background atau sudah ditutup (bukan force-stop).
  Future<bool> syncSchedulesNotifications({
    required List<SleepSchedule> schedules,
    required AppSettings settings,
  }) async {
    await initialize();

    try {
      await _cancelManagedScheduleNotifications();

      if (!settings.notifications) return true;

      final notificationsAllowed = await areNotificationsEnabled();
      if (!notificationsAllowed) {
        debugPrint('Notifikasi tidak dijadwalkan: izin POST_NOTIFICATIONS belum aktif.');
        return false;
      }

      final activeSchedules = schedules.where((schedule) => schedule.active);
      if (activeSchedules.isEmpty) return true;

      final exactAllowed = await canScheduleExactAlarms();
      final scheduleMode = exactAllowed
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      final now = tz.TZDateTime.now(tz.local);
      var scheduledCount = 0;
      // Di Android, pengingat sebelum Sleep Lock dijadwalkan oleh
      // AlarmManager.setAlarmClock native (SleepLockAlarmScheduler) agar
      // tepat detik ke-00, memakai kanal IMPORTANCE_HIGH, dan ikut mencatat
      // entri ke NotificationLogProvider. Flutter hanya menjadi fallback
      // untuk platform lain agar notifikasi tidak muncul ganda.
      final nativeHandlesReminder =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

      for (final schedule in activeSchedules) {
        final bedMinutes =
            SleepValidators.parseMinutesOfDay(schedule.bedtime);
        final wakeMinutes =
            SleepValidators.parseMinutesOfDay(schedule.waketime);

        if (bedMinutes == null || wakeMinutes == null) {
          debugPrint('Jadwal ${schedule.id} dilewati: format jam tidak valid.');
          continue;
        }

        for (final dayLabel in schedule.days) {
          final weekday = weekdayFromLabel(dayLabel);
          if (weekday == null) continue;

          final targets = resolveScheduleTargets(
            bedtimeWeekday: weekday,
            bedMinutes: bedMinutes,
            wakeMinutes: wakeMinutes,
            reminderMinutes: settings.reminderMinutes,
            now: now,
          );

          final dayIndex = weekday - DateTime.monday;
          final reminderId = _scheduleNotificationId(
            schedule.id,
            dayIndex,
            isWakeAlarm: false,
          );

          if (!nativeHandlesReminder) {
            await _plugin.zonedSchedule(
              id: reminderId,
              title: bedtimeReminderMessage(
                reminderMinutes: settings.reminderMinutes,
                bedtime: schedule.bedtime,
              ),
              body:
                  'Jadwal ${schedule.label} dimulai pukul ${schedule.bedtime}. '
                  'Siapkan diri untuk tidur.',
              scheduledDate: targets.reminderTarget,
              notificationDetails: _details(),
              androidScheduleMode: scheduleMode,
              matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
              payload:
                  '$_scheduledPayloadPrefix' 'bedtime:${schedule.id}:$dayLabel',
            );
            scheduledCount++;
          }

          if (settings.wakeAlarmEnabled) {
            final wakeId = _scheduleNotificationId(
              schedule.id,
              dayIndex,
              isWakeAlarm: true,
            );

            await _plugin.zonedSchedule(
              id: wakeId,
              title: 'Alarm Bangun Sleeply: ${schedule.label}',
              body:
                  'Waktunya bangun! Alarm dijadwalkan pukul '
                  '${schedule.waketime}. Tunda ${settings.snoozeMinutes} menit.',
              scheduledDate: targets.wakeTarget,
              notificationDetails: _details(isAlarm: true),
              androidScheduleMode: scheduleMode,
              matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
              payload: '$_scheduledPayloadPrefix' 'wake:${schedule.id}:$dayLabel',
            );
            scheduledCount++;
          }
        }
      }

      debugPrint(
        'Sleeply: $scheduledCount notifikasi terjadwal. '
        'Alarm presisi: $exactAllowed.',
      );
      return true;
    } catch (e, stackTrace) {
      debugPrint('Gagal menjadwalkan notifikasi Sleeply: $e');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  /// Memetakan label hari jadwal (Indonesia) ke [DateTime.weekday].
  @visibleForTesting
  static int? weekdayFromLabel(String label) {
    switch (label.trim().toLowerCase()) {
      case 'sen':
      case 'senin':
        return DateTime.monday;
      case 'sel':
      case 'selasa':
        return DateTime.tuesday;
      case 'rab':
      case 'rabu':
        return DateTime.wednesday;
      case 'kam':
      case 'kamis':
        return DateTime.thursday;
      case 'jum':
      case 'jumat':
      case "jum'at":
        return DateTime.friday;
      case 'sab':
      case 'sabtu':
        return DateTime.saturday;
      case 'min':
      case 'minggu':
        return DateTime.sunday;
      default:
        return null;
    }
  }

  /// Waktu kemunculan berikutnya (tepat setelah [now]) untuk hari [weekday]
  /// pada menit ke-[minuteOfDay] di zona waktu lokal.
  @visibleForTesting
  static tz.TZDateTime nextWeekdayAt({
    required int weekday,
    required int minuteOfDay,
    required tz.TZDateTime now,
  }) {
    final daysUntil = (weekday - now.weekday + 7) % 7;
    var target = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + daysUntil,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    );

    if (!target.isAfter(now)) {
      target = tz.TZDateTime(
        tz.local,
        target.year,
        target.month,
        target.day + 7,
        target.hour,
        target.minute,
      );
    }

    return target;
  }

  /// Menghitung target pengingat tidur dan alarm bangun secara terpisah.
  ///
  /// - Pengingat: `bedtime - reminderMinutes`; bila untuk kemunculan terdekat
  ///   waktunya sudah lewat, dijadwalkan pada minggu berikutnya.
  /// - Alarm bangun: kemunculan berikutnya dari jam bangun (hari bangun
  ///   mengikuti hari waktu tidur; `+1` hari bila jam bangun <= jam tidur),
  ///   sehingga alarm tetap terjadwal walau jam tidur hari ini sudah lewat
  ///   dan jam bangun lewat tengah malam masih di depan.
  @visibleForTesting
  static ({tz.TZDateTime reminderTarget, tz.TZDateTime wakeTarget})
      resolveScheduleTargets({
    required int bedtimeWeekday,
    required int bedMinutes,
    required int wakeMinutes,
    required int reminderMinutes,
    required tz.TZDateTime now,
  }) {
    final bedtimeTarget = nextWeekdayAt(
      weekday: bedtimeWeekday,
      minuteOfDay: bedMinutes,
      now: now,
    );

    var reminderTarget = bedtimeTarget.subtract(
      Duration(minutes: reminderMinutes),
    );
    if (!reminderTarget.isAfter(now)) {
      reminderTarget = tz.TZDateTime(
        tz.local,
        reminderTarget.year,
        reminderTarget.month,
        reminderTarget.day + 7,
        reminderTarget.hour,
        reminderTarget.minute,
      );
    }

    final wakeDayOffset = wakeMinutes <= bedMinutes ? 1 : 0;
    final wakeWeekday = ((bedtimeWeekday - 1 + wakeDayOffset) % 7) + 1;
    final wakeTarget = nextWeekdayAt(
      weekday: wakeWeekday,
      minuteOfDay: wakeMinutes,
      now: now,
    );

    return (reminderTarget: reminderTarget, wakeTarget: wakeTarget);
  }

  int _scheduleNotificationId(
    String scheduleId,
    int dayIndex, {
    required bool isWakeAlarm,
  }) {
    // Hash stabil agar ID tetap sama setelah aplikasi dibuka ulang.
    var hash = 0x811C9DC5;
    for (final codeUnit in scheduleId.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }

    final scheduleBucket = hash % 1000000;
    return _scheduledIdBase +
        (scheduleBucket * 14) +
        (dayIndex * 2) +
        (isWakeAlarm ? 1 : 0);
  }

  Future<void> _cancelManagedScheduleNotifications() async {
    // Hapus jadwal lama dari implementasi sebelumnya dan semua jadwal
    // Sleeply yang dikelola versi ini, tanpa menghapus alarm tunda/test.
    await _plugin.cancel(id: _legacyReminderNotifId);
    await _plugin.cancel(id: _legacyWakeAlarmNotifId);

    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending) {
      if (request.payload?.startsWith(_scheduledPayloadPrefix) ?? false) {
        await _plugin.cancel(id: request.id);
      }
    }
  }

  // ============================================================
  // SNOOZE ALARM
  // ============================================================

  Future<void> scheduleSnoozeAlarm(int snoozeMinutes) async {
    await initialize();

    try {
      if (!await areNotificationsEnabled()) return;

      final exactAllowed = await canScheduleExactAlarms();
      final target = tz.TZDateTime.now(tz.local).add(
        Duration(minutes: snoozeMinutes),
      );

      await _plugin.zonedSchedule(
        id: _snoozeAlarmNotifId,
        title: 'Alarm Tunda Sleeply',
        body: 'Waktu tunda $snoozeMinutes menit selesai. Waktunya bangun!',
        scheduledDate: target,
        notificationDetails: _details(isAlarm: true),
        androidScheduleMode: exactAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'sleeply.snooze',
      );
    } catch (e, stackTrace) {
      debugPrint('Gagal menjadwalkan alarm tunda: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Gagal membatalkan seluruh notifikasi: $e');
    }
  }
}
