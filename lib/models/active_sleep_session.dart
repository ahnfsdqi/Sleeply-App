class ActiveSleepSession {
  const ActiveSleepSession({
    required this.active,
    required this.startTimeMs,
    required this.bedtime,
    required this.waketime,
    this.scheduleId,
  });

  final bool active;
  final int startTimeMs;
  final String bedtime;
  final String waketime;
  final String? scheduleId;

  Map<String, dynamic> toJson() {
    return {
      'active': active,
      'startTimeMs': startTimeMs,
      'bedtime': bedtime,
      'waketime': waketime,
      'scheduleId': scheduleId,
    };
  }

  factory ActiveSleepSession.fromJson(Map<String, dynamic> json) {
    return ActiveSleepSession(
      active: (json['active'] as bool?) ?? false,
      startTimeMs: (json['startTimeMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      bedtime: (json['bedtime'] as String?) ?? '22:30',
      waketime: (json['waketime'] as String?) ?? '05:30',
      scheduleId: json['scheduleId'] as String?,
    );
  }
}
