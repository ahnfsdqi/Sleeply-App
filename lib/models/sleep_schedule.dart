import '../utils/date_formatters.dart';

class SleepSchedule {
  const SleepSchedule({
    required this.id,
    required this.label,
    required this.bedtime,
    required this.waketime,
    required this.days,
    required this.sleepMusicId,
    required this.wakeMusicId,
    required this.active,
    this.updatedAtMs,
  });

  static const List<String> allDays = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  final String id;
  final String label;
  final String bedtime;
  final String waketime;
  final List<String> days;
  final String sleepMusicId;
  final String wakeMusicId;
  final bool active;
  final int? updatedAtMs;

  /// Memetakan label hari Indonesia (singkat maupun lengkap) ke
  /// [DateTime.weekday]. Mengembalikan null bila label tidak dikenal.
  static int? weekdayFromLabel(String label) {
    switch (label.trim().toLowerCase()) {
      case 'sen':
      case 'senin':
        return DateTime.monday;
      case 'sel':
      case 'selasa':
        return DateTime.tuesday;
      case 'rab':
      case 'rabu':
        return DateTime.wednesday;
      case 'kam':
      case 'kamis':
        return DateTime.thursday;
      case 'jum':
      case 'jumat':
      case "jum'at":
        return DateTime.friday;
      case 'sab':
      case 'sabtu':
        return DateTime.saturday;
      case 'min':
      case 'minggu':
        return DateTime.sunday;
      default:
        return null;
    }
  }

  /// True bila jadwal aktif pada hari [date]. Daftar hari kosong
  /// diperlakukan sebagai setiap hari (sama seperti penjadwal native).
  bool isActiveOn(DateTime date) {
    final normalized = days
        .map((day) => day.trim())
        .where((day) => day.isNotEmpty)
        .toList(growable: false);
    if (normalized.isEmpty) return true;
    return normalized.any(
      (label) => weekdayFromLabel(label) == date.weekday,
    );
  }

  /// Waktu aktivasi berikutnya tepat setelah [now] pada hari aktif jadwal,
  /// dengan detik dan milidetik 0.
  DateTime? nextActivationAt(DateTime now) {
    final parts = bedtime.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0].trim());
    final minute = int.tryParse(parts[1].trim());
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;

    for (var offset = 0; offset <= 7; offset++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        hour,
        minute,
      );
      if (!candidate.isAfter(now)) continue;
      if (isActiveOn(candidate)) return candidate;
    }
    return null;
  }

  /// Label ringkas untuk info "Aktif berikutnya", mis. `Hari ini, 13:45` atau
  /// `Sen, 13:45`.
  String nextActivationLabel(DateTime now) {
    final next = nextActivationAt(now);
    if (next == null) return 'Tidak ada hari aktif';
    final isToday =
        next.year == now.year && next.month == now.month && next.day == now.day;
    final dayLabel = isToday ? 'Hari ini' : DateFormatters.shortWeekday(next);
    final hh = next.hour.toString().padLeft(2, '0');
    final mm = next.minute.toString().padLeft(2, '0');
    return '$dayLabel, $hh:$mm';
  }

  SleepSchedule copyWith({
    String? id,
    String? label,
    String? bedtime,
    String? waketime,
    List<String>? days,
    String? sleepMusicId,
    String? wakeMusicId,
    bool? active,
    int? updatedAtMs,
  }) {
    return SleepSchedule(
      id: id ?? this.id,
      label: label ?? this.label,
      bedtime: bedtime ?? this.bedtime,
      waketime: waketime ?? this.waketime,
      days: days ?? List<String>.from(this.days),
      sleepMusicId: sleepMusicId ?? this.sleepMusicId,
      wakeMusicId: wakeMusicId ?? this.wakeMusicId,
      active: active ?? this.active,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'bedtime': bedtime,
      'waketime': waketime,
      'days': days,
      'sleepMusicId': sleepMusicId,
      'wakeMusicId': wakeMusicId,
      'active': active,
      'updatedAtMs': updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory SleepSchedule.fromJson(Map<String, dynamic> json, {String? docId}) {
    final rawDays = json['days'];
    final parsedDays = rawDays is List
        ? rawDays.map((e) => e.toString()).toList()
        : <String>[];
    return SleepSchedule(
      id: docId ?? (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      bedtime: (json['bedtime'] as String?) ?? '22:30',
      waketime: (json['waketime'] as String?) ?? '05:30',
      days: parsedDays,
      sleepMusicId: (json['sleepMusicId'] as String?) ?? 'itn-1',
      wakeMusicId: (json['wakeMusicId'] as String?) ?? 'alarm-1',
      active: (json['active'] as bool?) ?? false,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt(),
    );
  }

}
