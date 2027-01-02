class AppSettings {
  const AppSettings({
    this.deviceAdmin = true,
    this.notifications = true,
    this.reminderMinutes = 15,
    this.sleepGoal = 8.0,
    this.defaultSleepMusicId = 'itn-1',
    this.defaultWakeAlarmId = 'alarm-1',
  });

  final bool deviceAdmin;
  final bool notifications;
  final int reminderMinutes;
  final double sleepGoal;
  final String defaultSleepMusicId;
  final String defaultWakeAlarmId;

  AppSettings copyWith({
    bool? deviceAdmin,
    bool? notifications,
    int? reminderMinutes,
    double? sleepGoal,
    String? defaultSleepMusicId,
    String? defaultWakeAlarmId,
  }) {
    return AppSettings(
      deviceAdmin: deviceAdmin ?? this.deviceAdmin,
      notifications: notifications ?? this.notifications,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      sleepGoal: sleepGoal ?? this.sleepGoal,
      defaultSleepMusicId: defaultSleepMusicId ?? this.defaultSleepMusicId,
      defaultWakeAlarmId: defaultWakeAlarmId ?? this.defaultWakeAlarmId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'deviceAdmin': deviceAdmin,
      'notifications': notifications,
      'reminderMinutes': reminderMinutes,
      'sleepGoal': sleepGoal,
      'defaultSleepMusicId': defaultSleepMusicId,
      'defaultWakeAlarmId': defaultWakeAlarmId,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawGoal = (json['sleepGoal'] as num?)?.toDouble() ?? 8.0;
    final clampedGoal = rawGoal.clamp(4.0, 8.0);
    final rawReminder = (json['reminderMinutes'] as num?)?.toInt() ?? 15;
    return AppSettings(
      deviceAdmin: (json['deviceAdmin'] as bool?) ?? true,
      notifications: (json['notifications'] as bool?) ?? true,
      reminderMinutes: rawReminder.clamp(1, 60),
      sleepGoal: clampedGoal,
      defaultSleepMusicId: (json['defaultSleepMusicId'] as String?) ?? 'itn-1',
      defaultWakeAlarmId: (json['defaultWakeAlarmId'] as String?) ?? 'alarm-1',
    );
  }
}
