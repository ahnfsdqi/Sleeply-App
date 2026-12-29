class SleepRecord {
  const SleepRecord({
    required this.id,
    required this.timestamp,
    required this.dateLabel,
    required this.shortDay,
    required this.bedtime,
    required this.waketime,
    required this.durationHours,
    required this.durationLabel,
    this.cancelled = false,
    this.targetDurationHours,
  });

  final String id;
  final int timestamp;
  final String dateLabel;
  final String shortDay;
  final String bedtime;
  final String waketime;
  final double durationHours;
  final String durationLabel;
  final bool cancelled;

  /// Total durasi sesi yang tidak dibatalkan. Dipakai untuk menghitung satu
  /// hari target setelah beberapa sesi pada tanggal yang sama digabung.
  final double? targetDurationHours;

  double get targetEligibleHours => targetDurationHours ?? durationHours;

  SleepRecord copyWith({
    String? id,
    int? timestamp,
    String? dateLabel,
    String? shortDay,
    String? bedtime,
    String? waketime,
    double? durationHours,
    String? durationLabel,
    bool? cancelled,
    double? targetDurationHours,
  }) {
    return SleepRecord(
      id: id ?? this.id,
      timestamp: timestamp ?? this.timestamp,
      dateLabel: dateLabel ?? this.dateLabel,
      shortDay: shortDay ?? this.shortDay,
      bedtime: bedtime ?? this.bedtime,
      waketime: waketime ?? this.waketime,
      durationHours: durationHours ?? this.durationHours,
      durationLabel: durationLabel ?? this.durationLabel,
      cancelled: cancelled ?? this.cancelled,
      targetDurationHours: targetDurationHours ?? this.targetDurationHours,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'timestamp': timestamp,
      'dateLabel': dateLabel,
      'shortDay': shortDay,
      'bedtime': bedtime,
      'waketime': waketime,
      'durationHours': durationHours,
      'durationLabel': durationLabel,
      'cancelled': cancelled,
      if (targetDurationHours != null)
        'targetDurationHours': targetDurationHours,
    };
  }

  factory SleepRecord.fromJson(Map<String, dynamic> json, {String? docId}) {
    return SleepRecord(
      id: docId ?? (json['id'] as String?) ?? '',
      timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
      dateLabel: (json['dateLabel'] as String?) ?? '',
      shortDay: (json['shortDay'] as String?) ?? '',
      bedtime: (json['bedtime'] as String?) ?? '22:30',
      waketime: (json['waketime'] as String?) ?? '05:30',
      durationHours: (json['durationHours'] as num?)?.toDouble() ?? 0.0,
      durationLabel: (json['durationLabel'] as String?) ?? '0 Jam 00 Mnt',
      cancelled: (json['cancelled'] as bool?) ?? false,
      targetDurationHours: (json['targetDurationHours'] as num?)?.toDouble(),
    );
  }
}
