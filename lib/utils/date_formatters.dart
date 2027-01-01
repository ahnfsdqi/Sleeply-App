import 'package:intl/intl.dart';

class DateFormatters {
  DateFormatters._();

  static const List<String> _shortWeekdaysId = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static const List<String> _fullWeekdaysId = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _shortMonthsId = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _fullMonthsId = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static String shortWeekday(DateTime date) =>
      _shortWeekdaysId[(date.weekday - 1).clamp(0, 6)];

  static String fullWeekday(DateTime date) =>
      _fullWeekdaysId[(date.weekday - 1).clamp(0, 6)];

  static String shortMonth(DateTime date) =>
      _shortMonthsId[(date.month - 1).clamp(0, 11)];

  static String fullMonth(DateTime date) =>
      _fullMonthsId[(date.month - 1).clamp(0, 11)];

  static String formatRecordDateLabel(DateTime date) {
    return '${shortWeekday(date)}, ${date.day} ${shortMonth(date)} ${date.year}';
  }

  static String formatFullIndonesianDate(DateTime date) {
    return '${fullWeekday(date)}, ${date.day} ${fullMonth(date)}';
  }

  /// Format ringkas tanpa tahun, mis. `Jum, 1 Jan`.
  static String formatShortIndonesianDate(DateTime date) {
    return '${shortWeekday(date)}, ${date.day} ${shortMonth(date)}';
  }

  static String formatMonthYear(DateTime date) {
    return '${fullMonth(date)} ${date.year}';
  }

  static String formatDotDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd.$mm.${date.year}';
  }

  static String formatShortDotDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd.$mm';
  }

  static String formatDayMonthShort(DateTime date) {
    return '${date.day} ${shortMonth(date)}';
  }

  static String formatHHMM(DateTime date) => DateFormat('HH:mm').format(date);

  static (int hours, int minutes) splitHoursMinutes(double durationHours) {
    final totalMins = (durationHours * 60).round().clamp(0, 24 * 60);
    return (totalMins ~/ 60, totalMins % 60);
  }

  static String formatGoalHours(double durationHours) {
    final (h, m) = splitHoursMinutes(durationHours);
    return m == 0 ? '$h Jam' : '${h}j ${m}m';
  }

  static String formatGoalShort(double durationHours) {
    final (h, m) = splitHoursMinutes(durationHours);
    return m == 0 ? '${h}j' : '${h}j ${m}m';
  }

  /// Format durasi aktual (jam desimal) tanpa batas 24 jam, mis. `0j 2m`.
  static String formatHoursAsHM(double durationHours) {
    final minutes = durationHours.isFinite && durationHours > 0
        ? (durationHours * 60).round()
        : 0;
    return formatMinsToHM(minutes);
  }

  static String formatDurationLabel(int totalMinutes) {
    final safe = totalMinutes < 0 ? 0 : totalMinutes;
    final h = safe ~/ 60;
    final m = safe % 60;
    return '$h Jam ${m.toString().padLeft(2, '0')} Mnt';
  }

  static String formatMinsToHM(int totalMinutes) {
    final safe = totalMinutes < 0 ? 0 : totalMinutes;
    final h = safe ~/ 60;
    final m = safe % 60;
    return '${h}j ${m}m';
  }

  static String formatBarDuration(double durationHours) {
    final (h, m) = splitHoursMinutes(durationHours);
    return m == 0 ? '$h jam' : '${h}j ${m}m';
  }

  static String getTimeGroupLabel(DateTime itemDate, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final startToday = DateTime(now.year, now.month, now.day);
    final startItem = DateTime(itemDate.year, itemDate.month, itemDate.day);
    final diffDays = startToday.difference(startItem).inDays;

    if (diffDays <= 6) return 'Minggu Ini';
    if (diffDays <= 13) return 'Minggu Lalu';
    return formatMonthYear(itemDate);
  }

  static DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
}
