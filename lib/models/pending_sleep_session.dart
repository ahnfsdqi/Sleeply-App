/// Sesi tidur yang sudah mencapai jam bangun jadwal tetapi belum ditutup
/// karena menunggu pengguna benar-benar membuka HP (ACTION_USER_PRESENT /
/// aplikasi dibuka kembali). Waktu selesai tidur baru dicatat saat itu juga.
class PendingSleepSession {
  const PendingSleepSession({
    required this.startTimeMs,
    required this.bedtime,
    required this.waketime,
    required this.wakeTargetMs,
    this.scheduleId,
  });

  final int startTimeMs;
  final String bedtime;
  final String waketime;
  final int wakeTargetMs;
  final String? scheduleId;

  Map<String, dynamic> toJson() {
    return {
      'startTimeMs': startTimeMs,
      'bedtime': bedtime,
      'waketime': waketime,
      'wakeTargetMs': wakeTargetMs,
      'scheduleId': scheduleId,
    };
  }

  factory PendingSleepSession.fromJson(Map<String, dynamic> json) {
    return PendingSleepSession(
      startTimeMs: (json['startTimeMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      bedtime: (json['bedtime'] as String?) ?? '22:30',
      waketime: (json['waketime'] as String?) ?? '05:30',
      wakeTargetMs: (json['wakeTargetMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      scheduleId: json['scheduleId'] as String?,
    );
  }
}
