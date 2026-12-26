class AppSettings {
  const AppSettings({
    this.deviceAdmin = true,
    this.notifications = true,
    this.reminderMinutes = 15,
    this.wakeAlarmEnabled = true,
    this.snoozeMinutes = 5,
    this.repeatCount = '3',
    this.sleepGoal = 8.0,
    this.themeMode = 'light',
    this.lockWallpaperIndex = 0,
    this.customLockWallpaperPath,
    this.defaultSleepMusicId = 'itn-1',
    this.defaultWakeAlarmId = 'alarm-1',
  });

  final bool deviceAdmin;
  final bool notifications;
  final int reminderMinutes;
  final bool wakeAlarmEnabled;
  final int snoozeMinutes;
  final String repeatCount;
  final double sleepGoal;
  final String themeMode;
  final int lockWallpaperIndex;
  final String? customLockWallpaperPath;
  final String defaultSleepMusicId;
  final String defaultWakeAlarmId;

  bool get isDark => themeMode == 'dark';

  String get repeatLabel {
    switch (repeatCount) {
      case '5':
        return '5 kali';
      case 'forever':
        return 'Terus menerus';
      default:
        return '3 kali';
    }
  }

  AppSettings copyWith({
    bool? deviceAdmin,
    bool? notifications,
    int? reminderMinutes,
    bool? wakeAlarmEnabled,
    int? snoozeMinutes,
    String? repeatCount,
    double? sleepGoal,
    String? themeMode,
    int? lockWallpaperIndex,
    String? customLockWallpaperPath,
    bool clearCustomWallpaper = false,
    String? defaultSleepMusicId,
    String? defaultWakeAlarmId,
  }) {
    return AppSettings(
      deviceAdmin: deviceAdmin ?? this.deviceAdmin,
      notifications: notifications ?? this.notifications,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      wakeAlarmEnabled: wakeAlarmEnabled ?? this.wakeAlarmEnabled,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      repeatCount: repeatCount ?? this.repeatCount,
      sleepGoal: sleepGoal ?? this.sleepGoal,
      themeMode: themeMode ?? this.themeMode,
      lockWallpaperIndex: lockWallpaperIndex ?? this.lockWallpaperIndex,
      customLockWallpaperPath: clearCustomWallpaper
          ? null
          : (customLockWallpaperPath ?? this.customLockWallpaperPath),
      defaultSleepMusicId: defaultSleepMusicId ?? this.defaultSleepMusicId,
      defaultWakeAlarmId: defaultWakeAlarmId ?? this.defaultWakeAlarmId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'deviceAdmin': deviceAdmin,
      'notifications': notifications,
      'reminderMinutes': reminderMinutes,
      'wakeAlarmEnabled': wakeAlarmEnabled,
      'snoozeMinutes': snoozeMinutes,
      'repeatCount': repeatCount,
      'sleepGoal': sleepGoal,
      'themeMode': themeMode,
      'lockWallpaperIndex': lockWallpaperIndex,
      'customLockWallpaperPath': customLockWallpaperPath,
      'defaultSleepMusicId': defaultSleepMusicId,
      'defaultWakeAlarmId': defaultWakeAlarmId,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawGoal = (json['sleepGoal'] as num?)?.toDouble() ?? 8.0;
    final clampedGoal = rawGoal.clamp(4.0, 8.0);
    final rawReminder = (json['reminderMinutes'] as num?)?.toInt() ?? 15;
    final rawSnooze = (json['snoozeMinutes'] as num?)?.toInt() ?? 5;
    return AppSettings(
      deviceAdmin: (json['deviceAdmin'] as bool?) ?? true,
      notifications: (json['notifications'] as bool?) ?? true,
      reminderMinutes: rawReminder.clamp(1, 180),
      wakeAlarmEnabled: (json['wakeAlarmEnabled'] as bool?) ?? true,
      snoozeMinutes: rawSnooze.clamp(1, 60),
      repeatCount: (json['repeatCount'] as String?) ?? '3',
      sleepGoal: clampedGoal,
      themeMode: (json['themeMode'] as String?) ?? 'light',
      lockWallpaperIndex: (json['lockWallpaperIndex'] as num?)?.toInt() ?? 0,
      customLockWallpaperPath: json['customLockWallpaperPath'] as String?,
      defaultSleepMusicId: (json['defaultSleepMusicId'] as String?) ?? 'itn-1',
      defaultWakeAlarmId: (json['defaultWakeAlarmId'] as String?) ?? 'alarm-1',
    );
  }
}
