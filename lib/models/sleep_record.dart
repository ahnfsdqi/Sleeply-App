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
    this.sessionCount = 1,
    this.mainDurationLabel,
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

  /// Jumlah sesi tidur yang digabung pada hari ini (minimal 1). Untuk catatan
  /// harian multi-sesi, [bedtime]/[waketime] mengikuti sesi tidur utama
  /// (durasi terlama), sedangkan [durationHours]/[durationLabel] adalah total.
  final int sessionCount;

  /// Label durasi sesi tidur utama (durasi terlama) pada hari multi-sesi.
  final String? mainDurationLabel;

  double get targetEligibleHours => targetDurationHours ?? durationHours;

  bool get isMultiSession => sessionCount > 1;

  /// Label total durasi harian; menyebut jumlah sesi saat lebih dari satu.
  String get dailyDurationLabel =>
      isMultiSession ? '$durationLabel ($sessionCount sesi)' : durationLabel;

  /// Rentang jam tidur; untuk multi-sesi memakai sesi terlama beserta durasinya.
  String get primarySessionRangeLabel {
    final range = '$bedtime - $waketime';
    if (!isMultiSession) return range;
    final mainDuration = mainDurationLabel;
    if (mainDuration == null || mainDuration.isEmpty) {
      return 'Utama: $range';
    }
    return 'Utama: $range ($mainDuration)';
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
      if (sessionCount > 1) 'sessionCount': sessionCount,
      if (mainDurationLabel != null) 'mainDurationLabel': mainDurationLabel,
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
      sessionCount: (json['sessionCount'] as num?)?.toInt() ?? 1,
      mainDurationLabel: json['mainDurationLabel'] as String?,
    );
  }
}
