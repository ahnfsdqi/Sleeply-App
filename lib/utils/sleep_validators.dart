import '../models/sleep_record.dart';
import '../models/sleep_schedule.dart';

class SleepValidators {
  SleepValidators._();

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static String? validateName(String? value, {String fieldLabel = 'Nama lengkap'}) {
    final trimmed = (value ?? '').trim();
    if (trimmed.length < 2) {
      return '$fieldLabel minimal 2 karakter.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = (value ?? '').trim();
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Format email tidak valid (contoh: nama@unida.gontor.ac.id).';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final val = value ?? '';
    if (val.length < 6) {
      return 'Kata sandi minimal 6 karakter.';
    }
    return null;
  }

  static String? validateScheduleLabel(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return 'Label jadwal tidak boleh kosong.';
    }
    return null;
  }

  static String? validateScheduleDays(List<String> days) {
    if (days.isEmpty) {
      return 'Pilih minimal 1 hari aktif.';
    }
    return null;
  }

  static String? validateScheduleTimes(String bedtime, String waketime) {
    final start = parseMinutesOfDay(bedtime);
    final end = parseMinutesOfDay(waketime);
    if (start == null || end == null) {
      return 'Format jam tidur atau jam bangun tidak valid.';
    }
    if (start == end) {
      return 'Jam tidur dan jam bangun tidak boleh sama persis.';
    }
    return null;
  }

  static int? parseMinutesOfDay(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  /// BB-02: Cutoff 04:00 pagi. Jam 00:00-03:59 masuk ke tanggal malam sebelumnya.
  static DateTime getEffectiveSleepDate(DateTime dateTime) {
    if (dateTime.hour < 4) {
      final prev = dateTime.subtract(const Duration(days: 1));
      return DateTime(prev.year, prev.month, prev.day, dateTime.hour, dateTime.minute);
    }
    return dateTime;
  }

  /// BB-04: Batas target durasi tidur 4-8 jam (maksimal 08:00).
  static double clampSleepGoal(int hours, int minutes) {
    final clampedHour = hours.clamp(4, 8);
    final clampedMin = (hours < 4 || clampedHour == 8) ? 0 : minutes.clamp(0, 59);
    return (clampedHour + clampedMin / 60.0).clamp(4.0, 8.0);
  }

  /// BB-03: Deteksi jadwal bertabrakan antar jadwal aktif di rentang mingguan (lintas tengah malam).
  static SleepSchedule? findConflictingSchedule(
    SleepSchedule candidate,
    List<SleepSchedule> existing,
  ) {
    if (!candidate.active) return null;
    final candIntervals = _weeklyIntervals(candidate);
    if (candIntervals.isEmpty) return null;

    for (final other in existing) {
      if (other.id == candidate.id || !other.active) continue;
      final otherIntervals = _weeklyIntervals(other);
      for (final a in candIntervals) {
        for (final b in otherIntervals) {
          if (a.$1 < b.$2 && b.$1 < a.$2) {
            return other;
          }
        }
      }
    }
    return null;
  }

  static List<(int, int)> _weeklyIntervals(SleepSchedule schedule) {
    final startMin = parseMinutesOfDay(schedule.bedtime);
    final endMin = parseMinutesOfDay(schedule.waketime);
    if (startMin == null || endMin == null) return const [];

    final duration = endMin > startMin ? (endMin - startMin) : (24 * 60 - startMin + endMin);
    const weekMins = 7 * 24 * 60;
    final intervals = <(int, int)>[];

    for (final day in schedule.days) {
      final dayIdx = SleepSchedule.allDays.indexOf(day);
      if (dayIdx < 0) continue;
      final baseStart = dayIdx * 24 * 60 + startMin;
      final baseEnd = baseStart + duration;
      intervals.add((baseStart, baseEnd));
      // Duplikasi ke minggu berikutnya dan sebelumnya agar overlap Minggu -> Senin terdeteksi.
      intervals.add((baseStart + weekMins, baseEnd + weekMins));
      intervals.add((baseStart - weekMins, baseEnd - weekMins));
    }
    return intervals;
  }

  /// BB-05 & BB-11: Hitung durasi menit antara dua jam (menangani lintas tengah malam).
  static int calculateMinutesBetweenTimes(String startHHMM, String endHHMM) {
    final start = parseMinutesOfDay(startHHMM);
    final end = parseMinutesOfDay(endHHMM);
    if (start == null || end == null) return 60;
    var adjustedEnd = end;
    if (adjustedEnd <= start) {
      adjustedEnd += 24 * 60;
    }
    return (adjustedEnd - start).clamp(1, 24 * 60);
  }

  static bool isOvertimeCancel(int elapsedMinutes) => elapsedMinutes < 60;

  static bool isEarlyWake(int elapsedMinutes) => elapsedMinutes >= 60;
}

class ReportSummary {
  const ReportSummary({
    required this.averageHours,
    required this.totalHours,
    required this.targetDays,
    required this.totalDays,
    required this.longestRecord,
    required this.shortestRecord,
  });

  final double averageHours;
  final double totalHours;
  final int targetDays;
  final int totalDays;
  final SleepRecord? longestRecord;
  final SleepRecord? shortestRecord;

  double get targetPercentage =>
      totalDays == 0 ? 0.0 : (targetDays / totalDays).clamp(0.0, 1.0);

  /// BB-10: Guard clause aman untuk 0 data tanpa pembagian nol atau NaN.
  factory ReportSummary.fromRecords(List<SleepRecord> records, double goalHours) {
    if (records.isEmpty) {
      return const ReportSummary(
        averageHours: 0.0,
        totalHours: 0.0,
        targetDays: 0,
        totalDays: 0,
        longestRecord: null,
        shortestRecord: null,
      );
    }

    var total = 0.0;
    var hitDays = 0;
    var longest = records.first;
    var shortest = records.first;

    for (final r in records) {
      total += r.durationHours;
      if (!r.cancelled && r.durationHours >= goalHours) {
        hitDays++;
      }
      if (r.durationHours > longest.durationHours) {
        longest = r;
      }
      if (r.durationHours < shortest.durationHours) {
        shortest = r;
      }
    }

    return ReportSummary(
      averageHours: total / records.length,
      totalHours: total,
      targetDays: hitDays,
      totalDays: records.length,
      longestRecord: longest,
      shortestRecord: shortest,
    );
  }
}
