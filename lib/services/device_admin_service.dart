import 'package:flutter/services.dart';

import '../models/sleep_schedule.dart';

typedef SleepLockTriggerHandler = Future<void> Function(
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
    return null;
  }

  void setSleepLockTriggerHandler(SleepLockTriggerHandler? handler) {
    _sleepLockTriggerHandler = handler;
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

  /// Memanggil DevicePolicyManager.lockNow() melalui native Android MethodChannel.
  Future<bool> lockNow() async {
    try {
      final result = await _channel.invokeMethod<bool>('lockNow');
      return result ?? false;
    } on MissingPluginException {
      return false;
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
  Future<void> syncSleepSchedules(List<SleepSchedule> schedules) async {
    try {
      final payload = schedules
          .map((schedule) => schedule.toJson())
          .toList(growable: false);
      await _channel.invokeMethod<void>('syncSleepSchedules', {
        'schedules': payload,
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
