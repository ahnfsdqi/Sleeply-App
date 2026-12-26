import 'package:flutter/foundation.dart';
import '../models/app_settings.dart';
import '../services/device_admin_service.dart';
import '../services/local_cache_service.dart';
import '../utils/sleep_validators.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._cache, this._deviceAdminService)
      : _settings = _cache.getSettings();

  final LocalCacheService _cache;
  final DeviceAdminService _deviceAdminService;

  AppSettings _settings;

  AppSettings get settings => _settings;
  bool get isDark => _settings.isDark;

  Future<void> syncSystemAdminStatus() async {
    final active = await _deviceAdminService.isAdminActive(
      fallbackState: _settings.deviceAdmin,
    );
    if (active != _settings.deviceAdmin) {
      _settings = _settings.copyWith(deviceAdmin: active);
      await _cache.saveSettings(_settings);
      notifyListeners();
    }
  }

  Future<bool> enableDeviceAdmin() async {
    final granted = await _deviceAdminService.requestAdminPermission();
    _settings = _settings.copyWith(deviceAdmin: granted);
    await _cache.saveSettings(_settings);
    notifyListeners();
    return granted;
  }

  Future<void> disableDeviceAdmin() async {
    await _deviceAdminService.removeAdminPermission();
    _settings = _settings.copyWith(deviceAdmin: false);
    await _cache.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> toggleNotifications() async {
    _settings = _settings.copyWith(notifications: !_settings.notifications);
    await _cache.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _settings = _settings.copyWith(
      themeMode: _settings.isDark ? 'light' : 'dark',
    );
    await _cache.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> updateSleepGoal(int hours, int minutes) async {
    final clamped = SleepValidators.clampSleepGoal(hours, minutes);
    _settings = _settings.copyWith(sleepGoal: clamped);
    await _cache.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> updateNotifAlarmSettings({
    required int reminderMinutes,
    required bool wakeAlarmEnabled,
    required int snoozeMinutes,
    required String repeatCount,
  }) async {
    _settings = _settings.copyWith(
      reminderMinutes: reminderMinutes.clamp(1, 180),
      wakeAlarmEnabled: wakeAlarmEnabled,
      snoozeMinutes: snoozeMinutes.clamp(1, 60),
      repeatCount: repeatCount,
    );
    await _cache.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> cycleLockWallpaper() async {
    if (_settings.customLockWallpaperPath != null) {
      _settings = _settings.copyWith(
        clearCustomWallpaper: true,
        lockWallpaperIndex: 1,
      );
    } else {
      _settings = _settings.copyWith(
        lockWallpaperIndex: (_settings.lockWallpaperIndex + 1) % 4,
      );
    }
    await _cache.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> setCustomLockWallpaper(String path) async {
    _settings = _settings.copyWith(customLockWallpaperPath: path);
    await _cache.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> updateDefaultMedia({
    String? sleepMusicId,
    String? wakeAlarmId,
  }) async {
    _settings = _settings.copyWith(
      defaultSleepMusicId: sleepMusicId,
      defaultWakeAlarmId: wakeAlarmId,
    );
    await _cache.saveSettings(_settings);
    notifyListeners();
  }
}
