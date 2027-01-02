import 'package:flutter/services.dart';

import '../models/sleep_schedule.dart';

typedef SleepLockTriggerHandler = Future<void> Function(
  Map<String, dynamic> data,
);

typedef WakeAlarmTriggerHandler = Future<void> Function(
  Map<String, dynamic> data,
);

typedef BedtimeReminderLogHandler = Future<void> Function(
  Map<String, dynamic> data,
);

class DeviceAdminService {
  DeviceAdminService() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static const MethodChannel _channel = MethodChannel(
    'id.ac.unida.sleeply/device_admin',
  );

  SleepLockTriggerHandler? _sleepLockTriggerHandler;
  Map<String, dynamic>? _stashedSleepLockTrigger;

  WakeAlarmTriggerHandler? _wakeAlarmTriggerHandler;
  Map<String, dynamic>? _stashedWakeAlarmTrigger;

  WakeAlarmTriggerHandler? _wakeSummaryTriggerHandler;
  Map<String, dynamic>? _stashedWakeSummaryTrigger;

  BedtimeReminderLogHandler? _bedtimeReminderLogHandler;
  final List<Map<String, dynamic>> _stashedReminderLogs = [];

  /// Menyimpan trigger yang sudah diambil lebih awal (mis. saat bootstrap)
  /// agar tetap dapat dibaca oleh alur pemulihan Sleep Lock di SplashScreen.
  void stashSleepLockTrigger(Map<String, dynamic>? trigger) {
    _stashedSleepLockTrigger = trigger;
  }

  Future<Map<String, dynamic>?> takeStashedSleepLockTrigger() async {
    final trigger = _stashedSleepLockTrigger;
    _stashedSleepLockTrigger = null;
    return trigger;
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'sleepLockTriggered') {
      final data = _normalizeMap(call.arguments);
      final handler = _sleepLockTriggerHandler;
      if (handler != null) {
        await handler(data.isEmpty ? const {'source': 'native_alarm'} : data);
      }
      return true;
    }
    if (call.method == 'wakeAlarmTriggered') {
      final data = _normalizeMap(call.arguments);
      final normalized =
          data.isEmpty ? const {'source': 'native_wake_alarm'} : data;
      final handler = _wakeAlarmTriggerHandler;
      if (handler != null) {
        await handler(normalized);
      } else {
        // Simpan sampai handler Flutter terpasang (mis. cold start).
        _stashedWakeAlarmTrigger = normalized;
      }
      return true;
    }
    if (call.method == 'wakeSummaryTriggered') {
      final data = _normalizeMap(call.arguments);
      final normalized = data.isEmpty
          ? const {'source': 'native_user_present'}
          : data;
      final handler = _wakeSummaryTriggerHandler;
      if (handler != null) {
        await handler(normalized);
      } else {
        _stashedWakeSummaryTrigger = normalized;
      }
      return true;
    }
    if (call.method == 'bedtimeReminderLogged') {
      final data = _normalizeMap(call.arguments);
      if (data.isNotEmpty) {
        final handler = _bedtimeReminderLogHandler;
        if (handler != null) {
          await handler(data);
        } else {
          _stashedReminderLogs.add(data);
        }
      }
      return true;
    }
    return null;
  }

  void setSleepLockTriggerHandler(SleepLockTriggerHandler? handler) {
    _sleepLockTriggerHandler = handler;
  }

  void setWakeAlarmTriggerHandler(WakeAlarmTriggerHandler? handler) {
    _wakeAlarmTriggerHandler = handler;
  }

  void setWakeSummaryTriggerHandler(WakeAlarmTriggerHandler? handler) {
    _wakeSummaryTriggerHandler = handler;
  }

  void setBedtimeReminderLogHandler(BedtimeReminderLogHandler? handler) {
    _bedtimeReminderLogHandler = handler;
  }

  /// Mengambil seluruh log pengingat yang tercatat native (termasuk yang
  /// muncul saat aplikasi ditutup) lalu menghapusnya dari penyimpanan native.
  Future<List<Map<String, dynamic>>> consumePendingBedtimeReminderLogs() async {
    final results = <Map<String, dynamic>>[];
    if (_stashedReminderLogs.isNotEmpty) {
      results.addAll(_stashedReminderLogs);
      _stashedReminderLogs.clear();
    }
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'consumeBedtimeReminderLogs',
      );
      if (raw is List) {
        for (final item in raw) {
          final map = _normalizeMap(item);
          if (map.isNotEmpty) results.add(map);
        }
      }
    } on MissingPluginException {
      // Platform non-Android tidak memiliki log pengingat native.
    } on PlatformException {
      // Abaikan; log live tetap dipakai.
    }
    return results;
  }

  void stashWakeSummaryTrigger(Map<String, dynamic>? trigger) {
    _stashedWakeSummaryTrigger = trigger;
  }

  Future<Map<String, dynamic>?> takeStashedWakeSummaryTrigger() async {
    final trigger = _stashedWakeSummaryTrigger;
    _stashedWakeSummaryTrigger = null;
    return trigger;
  }

  void stashWakeAlarmTrigger(Map<String, dynamic>? trigger) {
    _stashedWakeAlarmTrigger = trigger;
  }

  Future<Map<String, dynamic>?> takeStashedWakeAlarmTrigger() async {
    final trigger = _stashedWakeAlarmTrigger;
    _stashedWakeAlarmTrigger = null;
    return trigger;
  }

  static Map<String, dynamic> _normalizeMap(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    return raw.map((key, value) {
      return MapEntry(key.toString(), value);
    });
  }

  Future<bool> isAdminActive({bool fallbackState = true}) async {
    try {
      final result = await _channel.invokeMethod<bool>('isAdminActive');
      return result ?? fallbackState;
    } on MissingPluginException {
      return fallbackState;
    } on PlatformException {
      return fallbackState;
    }
  }

  Future<bool> requestAdminPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestAdminPermission',
      );
      return result ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> removeAdminPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>('removeAdminPermission');
      return result ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  /// Menyalakan/mematikan penjaga layar Sleep Lock di Android (foreground service).
  Future<void> setSleepLockActive(bool active) async {
    try {
      await _channel.invokeMethod<void>('setSleepLockActive', {
        'active': active,
      });
    } on MissingPluginException {
      // Platform non-Android (web/desktop/iOS) tidak memerlukan penjaga native.
    } on PlatformException {
      // Jangan ganggu sesi tidur bila izin/OS menolak penjaga native.
    }
  }

  /// Mengaktifkan penegakan penguncian Sleep Lock native (tanpa screen
  /// pinning sistem agar dialog "App is pinned" tidak muncul).
  Future<bool> enableKioskLock() async {
    try {
      final result = await _channel.invokeMethod<bool>('enableKioskLock');
      return result ?? false;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  /// Mematikan penegakan penguncian Sleep Lock native. Dipanggil hanya
  /// setelah jawaban matematika benar atau saat alarm bangun tiba.
  Future<bool> disableKioskLock() async {
    try {
      final result = await _channel.invokeMethod<bool>('disableKioskLock');
      return result ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  /// Menjadwalkan alarm bangun native memakai AlarmManager.setAlarmClock
  /// tepat pada detik ke-00 jam bangun target.
  Future<void> scheduleWakeAlarm({
    required int triggerAtMs,
    String? scheduleId,
    String? scheduleTitle,
    int? startTimeMs,
    String? bedtime,
    String? waketime,
  }) async {
    try {
      await _channel.invokeMethod<void>('scheduleWakeAlarm', {
        'triggerAtMs': triggerAtMs,
        'scheduleId': scheduleId,
        'scheduleTitle': scheduleTitle,
        'startTimeMs': startTimeMs,
        'bedtime': bedtime,
        'waketime': waketime,
      });
    } on MissingPluginException {
      // Non-Android memakai timer Flutter.
    } on PlatformException {
      // Timer Flutter tetap menjadi cadangan.
    }
  }

  Future<void> cancelWakeAlarm() async {
    try {
      await _channel.invokeMethod<void>('cancelWakeAlarm');
    } on MissingPluginException {
      // Tidak ada alarm native.
    } on PlatformException {
      // Abaikan.
    }
  }

  /// Menghapus notifikasi full-screen alarm bangun setelah pengguna
  /// menyelesaikan geseran "Slide to Unlock".
  Future<void> clearWakeAlarmNotification() async {
    try {
      await _channel.invokeMethod<void>('clearWakeAlarmNotification');
    } on MissingPluginException {
      // Platform non-Android tidak memiliki notifikasi alarm native.
    } on PlatformException {
      // Abaikan.
    }
  }

  /// Mengambil trigger alarm bangun native (cold start).
  Future<Map<String, dynamic>?> consumeWakeAlarmTrigger() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'consumeWakeAlarmTrigger',
      );
      final map = _normalizeMap(raw);
      return map.isEmpty ? null : map;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> clearPendingWakeAlarmTrigger() async {
    try {
      await _channel.invokeMethod<void>('clearPendingWakeAlarmTrigger');
    } on MissingPluginException {
      // Tidak ada trigger native.
    } on PlatformException {
      // Abaikan.
    }
  }

  /// Mengambil trigger "user present" (HP dibuka) yang membawa data sesi
  /// tidur pending (jam mulai, jam bangun jadwal, waktu unlock).
  Future<Map<String, dynamic>?> consumeWakeSummaryTrigger() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'consumeWakeSummaryTrigger',
      );
      final map = _normalizeMap(raw);
      return map.isEmpty ? null : map;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> clearPendingWakeSummaryTrigger() async {
    try {
      await _channel.invokeMethod<void>('clearPendingWakeSummaryTrigger');
    } on MissingPluginException {
      // Tidak ada trigger native.
    } on PlatformException {
      // Abaikan.
    }
  }

  /// Menyimpan sesi tidur pending (jam mulai, jam bangun jadwal)
  /// ke penyimpanan native agar tetap tersedia saat aplikasi mati.
  Future<void> savePendingSleep({
    required int startTimeMs,
    required String bedtime,
    required String waketime,
    required int wakeTargetMs,
    String? scheduleId,
  }) async {
    try {
      await _channel.invokeMethod<void>('savePendingSleep', {
        'startTimeMs': startTimeMs,
        'bedtime': bedtime,
        'waketime': waketime,
        'wakeTargetMs': wakeTargetMs,
        'scheduleId': scheduleId,
      });
    } on MissingPluginException {
      // Non-Android memakai penyimpanan cache Flutter.
    } on PlatformException {
      // Abaikan; cache Flutter tetap menjadi cadangan.
    }
  }

  /// Memeriksa apakah layar HP masih terkunci (keyguard aktif).
  Future<bool> isDeviceLocked() async {
    try {
      final locked = await _channel.invokeMethod<bool>('isDeviceLocked');
      return locked ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Menghapus sesi tidur pending di penyimpanan native.
  Future<void> clearPendingSleep() async {
    try {
      await _channel.invokeMethod<void>('clearPendingSleep');
    } on MissingPluginException {
      // Non-Android tidak menyimpan sesi pending native.
    } on PlatformException {
      // Abaikan.
    }
  }

  /// Mengambil snapshot sesi tidur pending native untuk pemulihan cold start.
  Future<Map<String, dynamic>?> getPendingSleepSnapshot() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'getPendingSleepSnapshot',
      );
      final map = _normalizeMap(raw);
      return map.isEmpty ? null : map;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Memeriksa apakah izin "Tampil di atas aplikasi lain" sudah aktif
  /// (Settings.canDrawOverlays di Android).
  Future<bool> canDrawOverlays({bool fallbackState = true}) async {
    try {
      final result = await _channel.invokeMethod<bool>('canDrawOverlays');
      return result ?? fallbackState;
    } on MissingPluginException {
      return fallbackState;
    } on PlatformException {
      return fallbackState;
    }
  }

  /// Memeriksa apakah izin "Tampil di atas aplikasi lain" sudah aktif.
  Future<bool> isOverlayPermissionGranted({bool fallbackState = true}) async {
    try {
      final result =
          await _channel.invokeMethod<bool>('isOverlayPermissionGranted');
      return result ?? fallbackState;
    } on MissingPluginException {
      return fallbackState;
    } on PlatformException {
      return fallbackState;
    }
  }

  /// Membuka pengaturan izin overlay Android dan menunggu hasilnya.
  Future<bool> requestOverlayPermission() async {
    try {
      final result =
          await _channel.invokeMethod<bool>('requestOverlayPermission');
      return result ?? false;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  /// Menyinkronkan jadwal aktif ke native agar AlarmManager dapat
  /// menjadwalkan pemicu Sleep Lock pada jam tidur masing-masing jadwal.
  Future<void> syncSleepSchedules(
    List<SleepSchedule> schedules, {
    int reminderMinutes = 15,
    bool notificationsEnabled = true,
    String? uid,
  }) async {
    try {
      final payload = schedules
          .map((schedule) => schedule.toJson())
          .toList(growable: false);
      await _channel.invokeMethod<void>('syncSleepSchedules', {
        'schedules': payload,
        'reminderMinutes': reminderMinutes,
        'notificationsEnabled': notificationsEnabled,
        'uid': uid,
      });
    } on MissingPluginException {
      // Non-Android tidak memerlukan AlarmManager native.
    } on PlatformException {
      // Jangan ganggu alur jadwal bila native menolak sinkronisasi.
    }
  }

  /// Mengambil pemicu Sleep Lock yang tersimpan dari intent native (cold start).
  Future<Map<String, dynamic>?> consumeSleepLockTrigger() async {
    try {
      final raw =
          await _channel.invokeMethod<dynamic>('consumeSleepLockTrigger');
      final map = _normalizeMap(raw);
      return map.isEmpty ? null : map;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> clearPendingSleepLockTrigger() async {
    try {
      await _channel.invokeMethod<void>('clearPendingSleepLockTrigger');
    } on MissingPluginException {
      // Tidak ada native trigger di platform ini.
    } on PlatformException {
      // Abaikan bila channel sedang tidak tersedia.
    }
  }
}
