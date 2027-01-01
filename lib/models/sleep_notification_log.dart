enum SleepNotificationType {
  sleepLockOn,
  sleepLockCompleted,
  sleepLockCancelled,
  bedtimeReminder,
}

class SleepNotificationLog {
  const SleepNotificationLog({
    required this.id,
    required this.type,
    required this.message,
    required this.timestampMs,
    this.isRead = false,
  });

  final String id;
  final SleepNotificationType type;
  final String message;
  final int timestampMs;
  final bool isRead;

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  String get statusLabel {
    switch (type) {
      case SleepNotificationType.sleepLockOn:
        return 'Sleep Lock On';
      case SleepNotificationType.sleepLockCompleted:
        return 'Selesai';
      case SleepNotificationType.sleepLockCancelled:
        return 'Dibatalkan';
      case SleepNotificationType.bedtimeReminder:
        return 'Pengingat';
    }
  }

  SleepNotificationLog copyWith({bool? isRead}) {
    return SleepNotificationLog(
      id: id,
      type: type,
      message: message,
      timestampMs: timestampMs,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'message': message,
      'timestampMs': timestampMs,
      'isRead': isRead,
    };
  }

  factory SleepNotificationLog.fromJson(Map<String, dynamic> json) {
    final rawType = json['type'] as String? ?? '';
    final type = SleepNotificationType.values.firstWhere(
      (value) => value.name == rawType,
      orElse: () => SleepNotificationType.sleepLockOn,
    );
    return SleepNotificationLog(
      id: (json['id'] as String?) ?? '',
      type: type,
      message: (json['message'] as String?) ?? '',
      timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
      isRead: (json['isRead'] as bool?) ?? false,
    );
  }
}
