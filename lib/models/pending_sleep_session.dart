/// Sesi tidur yang sudah mencapai jam bangun jadwal tetapi belum ditutup
/// karena menunggu pengguna benar-benar membuka HP (ACTION_USER_PRESENT /
/// aplikasi dibuka kembali). Waktu selesai tidur baru dicatat saat itu juga.
class PendingSleepSession {
  const PendingSleepSession({
    required this.startTimeMs,
    required this.bedtime,
    required this.waketime,
    required this.wakeTargetMs,
    this.wakeLimitMs,
    this.scheduleId,
  });

  final int startTimeMs;
  final String bedtime;
  final String waketime;
  final int wakeTargetMs;

  /// Batas akhir alarm boleh berbunyi:
  /// `wakeTarget + repeatCount * snoozeInterval` (ms epoch).
  /// `null` berarti tanpa batas (repeat "Terus menerus").
  final int? wakeLimitMs;
  final String? scheduleId;

  /// Apakah [time] masih dalam rentang alarm bangun yang diizinkan.
  bool isWithinWakeWindow(DateTime time) {
    final limit = wakeLimitMs;
    if (limit == null || limit <= 0) return true;
    return time.millisecondsSinceEpoch <= limit;
  }

  Map<String, dynamic> toJson() {
    return {
      'startTimeMs': startTimeMs,
      'bedtime': bedtime,
      'waketime': waketime,
      'wakeTargetMs': wakeTargetMs,
      'wakeLimitMs': wakeLimitMs,
      'scheduleId': scheduleId,
    };
  }

  factory PendingSleepSession.fromJson(Map<String, dynamic> json) {
    final limitRaw = (json['wakeLimitMs'] as num?)?.toInt();
    return PendingSleepSession(
      startTimeMs: (json['startTimeMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      bedtime: (json['bedtime'] as String?) ?? '22:30',
      waketime: (json['waketime'] as String?) ?? '05:30',
      wakeTargetMs: (json['wakeTargetMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      wakeLimitMs: (limitRaw == null || limitRaw <= 0) ? null : limitRaw,
      scheduleId: json['scheduleId'] as String?,
    );
  }
}
