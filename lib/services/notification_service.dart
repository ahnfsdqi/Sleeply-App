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

  static const int _testNotificationId = 1000;
  static const int _legacyReminderNotifId = 1001;
  static const int _legacyWakeAlarmNotifId = 1002;
  static const int _snoozeAlarmNotifId = 1003;
  static const int _scheduledIdBase = 20000;
  static const String _scheduledPayloadPrefix = 'sleeply.schedule.';

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }

    return _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
  }

  bool get isInitialized => _initialized;
  bool get hasNotificationPermission => _notificationsAllowed;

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
      isAlarm ? 'sleeply_wake_alarm' : 'sleeply_bedtime_reminder',
      isAlarm ? 'Alarm Bangun Sleeply' : 'Pengingat Tidur Sleeply',
      channelDescription: isAlarm
          ? 'Pengingat saat waktu bangun atau tunda alarm tiba.'
          : 'Pengingat otomatis sebelum jadwal tidur dimulai.',
      importance: Importance.max,
      priority: Priority.high,
      enableVibration: true,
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
  // REAL SYSTEM NOTIFICATION TEST
  // ============================================================

  /// Menampilkan notifikasi Android sungguhan, bukan dialog/banner Flutter.
  /// Fungsi ini dipanggil dari tombol lonceng pada halaman utama.
  Future<bool> showBedtimeReminderNow(int reminderMinutes) async {
    await initialize();

    try {
      var allowed = await areNotificationsEnabled();
      if (!allowed) {
        allowed = await requestNotificationPermission();
      }
      if (!allowed) return false;

      await _plugin.show(
        id: _testNotificationId,
        title: 'Tes Notifikasi Sleeply',
        body:
            'Notifikasi sistem aktif. Pengingat tidur akan muncul '
            '$reminderMinutes menit sebelum jadwal tidur.',
        notificationDetails: _details(),
        payload: 'sleeply.test.notification',
      );
      return true;
    } catch (e, stackTrace) {
      debugPrint('Gagal menampilkan notifikasi uji: $e');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  // ============================================================
  // SCHEDULE NOTIFICATIONS
  // ============================================================

  /// Kompatibilitas dengan pemanggilan lama yang hanya mengirim satu jadwal.
  Future<bool> syncScheduleNotifications({
    required SleepSchedule? activeSchedule,
    required AppSettings settings,
  }) {
    return syncSchedulesNotifications(
      schedules: activeSchedule == null ? const [] : [activeSchedule],
      settings: settings,
    );
  }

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
          final weekday = _weekdayFromLabel(dayLabel);
          if (weekday == null) continue;

          var bedtimeTarget = _nextWeekdayAt(
            weekday: weekday,
            minuteOfDay: bedMinutes,
            now: now,
          );
          var reminderTarget = bedtimeTarget.subtract(
            Duration(minutes: settings.reminderMinutes),
          );

          // Jika waktu pengingat untuk hari ini sudah lewat, jangan kirim
          // pengingat terlambat. Jadwalkan pengulangan minggu berikutnya.
          if (!reminderTarget.isAfter(now)) {
            bedtimeTarget = bedtimeTarget.add(const Duration(days: 7));
            reminderTarget = bedtimeTarget.subtract(
              Duration(minutes: settings.reminderMinutes),
            );
          }

          final dayIndex = weekday - DateTime.monday;
          final reminderId = _scheduleNotificationId(
            schedule.id,
            dayIndex,
            isWakeAlarm: false,
          );

          await _plugin.zonedSchedule(
            id: reminderId,
            title: 'Pengingat Tidur Sleeply: ${schedule.label}',
            body:
                'Waktu tidur dimulai dalam ${settings.reminderMinutes} menit '
                '(${schedule.bedtime}). Musik tidur siap menemani.',
            scheduledDate: reminderTarget,
            notificationDetails: _details(),
            androidScheduleMode: scheduleMode,
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
            payload: '$_scheduledPayloadPrefix' 'bedtime:${schedule.id}:$dayLabel',
          );
          scheduledCount++;

          if (settings.wakeAlarmEnabled) {
            final wakeDayOffset = wakeMinutes <= bedMinutes ? 1 : 0;
            final wakeTarget = tz.TZDateTime(
              tz.local,
              bedtimeTarget.year,
              bedtimeTarget.month,
              bedtimeTarget.day + wakeDayOffset,
              wakeMinutes ~/ 60,
              wakeMinutes % 60,
            );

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
              scheduledDate: wakeTarget,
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

  int? _weekdayFromLabel(String label) {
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

  tz.TZDateTime _nextWeekdayAt({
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
      target = target.add(const Duration(days: 7));
    }

    return target;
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
