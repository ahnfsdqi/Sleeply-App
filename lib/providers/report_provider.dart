import 'package:flutter/foundation.dart';
import '../models/sleep_record.dart';
import '../services/firestore_service.dart';
import '../utils/date_formatters.dart';
import '../utils/sleep_validators.dart';

enum ReportPeriodPreset { day, week, month, year, all, custom }

class ReportProvider extends ChangeNotifier {
  ReportProvider(this._firestoreService) {
    _resetToWeekRange();
  }

  final FirestoreService _firestoreService;

  List<SleepRecord> _allRecords = [];
  bool _isLoading = false;
  String? _errorMessage;

  ReportPeriodPreset _preset = ReportPeriodPreset.week;
  late DateTime _startDate;
  late DateTime _endDate;
  int? _selectedBarIndex;
  String? _loadedUid;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasData => _allRecords.isNotEmpty;
  bool get hasPeriodData => periodRecordsChronological.isNotEmpty;
  ReportPeriodPreset get preset => _preset;
  DateTime get startDate => _startDate;
  DateTime get endDate => _endDate;
  int? get selectedBarIndex => _selectedBarIndex;

  /// Membersihkan state laporan saat logout/ganti akun.
  void reset() {
    _allRecords = [];
    _isLoading = false;
    _errorMessage = null;
    _selectedBarIndex = null;
    _loadedUid = null;
    _resetToWeekRange();
    notifyListeners();
  }

  Future<void> loadReportData(String uid) async {
    if (_loadedUid != uid) {
      _allRecords = [];
      _selectedBarIndex = null;
      _resetToWeekRange();
    }
    _loadedUid = uid;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _allRecords = await _firestoreService.fetchAllHistoryForReport(uid);
      if (_preset == ReportPeriodPreset.week) {
        final range = presetRange(ReportPeriodPreset.week);
        _startDate = range.$1;
        _endDate = range.$2;
      }
      _selectedBarIndex = null;
    } catch (e) {
      _errorMessage = 'Gagal memuat laporan tidur: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void addLocalRecord(SleepRecord record) {
    _allRecords.insert(0, record);
    _selectedBarIndex = null;
    // Rentang pekan bersifat mengikuti data terbaru (berakhir hari ini bila
    // ada catatan hari ini, selain itu kemarin). Tanpa hitung ulang, catatan
    // baru dengan tanggal efektif hari ini tidak akan tampil di grafik karena
    // rentang lama masih berakhir kemarin.
    if (_preset == ReportPeriodPreset.week) {
      final range = presetRange(ReportPeriodPreset.week);
      _startDate = range.$1;
      _endDate = range.$2;
    }
    notifyListeners();
  }

  (DateTime, DateTime) presetRange(ReportPeriodPreset targetPreset) {
    final today = DateFormatters.startOfDay(DateTime.now());
    final hasToday = _allRecords.any((r) {
      final d = DateFormatters.startOfDay(
        SleepValidators.getEffectiveSleepDate(
          DateTime.fromMillisecondsSinceEpoch(r.timestamp),
        ),
      );
      return d == today;
    });

    switch (targetPreset) {
      case ReportPeriodPreset.day:
        final d = hasToday ? today : today.subtract(const Duration(days: 1));
        return (d, d);
      case ReportPeriodPreset.week:
        final end = hasToday ? today : today.subtract(const Duration(days: 1));
        return (end.subtract(const Duration(days: 6)), end);
      case ReportPeriodPreset.month:
        return (
          DateTime(today.year, today.month, 1),
          DateTime(today.year, today.month + 1, 0),
        );
      case ReportPeriodPreset.year:
        return (
          DateTime(today.year, 1, 1),
          DateTime(today.year, 12, 31),
        );
      case ReportPeriodPreset.all:
        if (_allRecords.isEmpty) return (today, today);
        final dates = _allRecords
            .map(
              (r) => DateFormatters.startOfDay(
                SleepValidators.getEffectiveSleepDate(
                  DateTime.fromMillisecondsSinceEpoch(r.timestamp),
                ),
              ),
            )
            .toList()
          ..sort();
        return (dates.first, dates.last);
      case ReportPeriodPreset.custom:
        return (_startDate, _endDate);
    }
  }

  void applyPeriod(
    ReportPeriodPreset preset,
    DateTime start,
    DateTime end,
  ) {
    _preset = preset;
    _startDate = DateFormatters.startOfDay(start);
    _endDate = DateFormatters.startOfDay(end);
    _selectedBarIndex = null;
    notifyListeners();
  }

  void resetToWeek() {
    _resetToWeekRange();
    _selectedBarIndex = null;
    notifyListeners();
  }

  void _resetToWeekRange() {
    _preset = ReportPeriodPreset.week;
    final range = presetRange(ReportPeriodPreset.week);
    _startDate = range.$1;
    _endDate = range.$2;
  }

  void selectBar(int? index) {
    _selectedBarIndex = index;
    notifyListeners();
  }

  /// Catatan harian dalam periode terpilih, digabung per tanggal efektif dan
  /// diurutkan kronologis (lama -> baru) untuk grafik.
  List<SleepRecord> get periodRecordsChronological {
    Iterable<SleepRecord> filtered;
    if (_preset == ReportPeriodPreset.all) {
      filtered = _allRecords;
    } else {
      final startMs = DateFormatters.startOfDay(_startDate).millisecondsSinceEpoch;
      final endMs = DateFormatters.startOfDay(_endDate).millisecondsSinceEpoch;
      filtered = _allRecords.where((r) {
        final d = DateFormatters.startOfDay(
          SleepValidators.getEffectiveSleepDate(
            DateTime.fromMillisecondsSinceEpoch(r.timestamp),
          ),
        ).millisecondsSinceEpoch;
        return d >= startMs && d <= endMs;
      });
    }
    return groupSleepRecordsByDate(filtered.toList());
  }

  ReportSummary summaryForPeriod(double sleepGoal) {
    return ReportSummary.fromRecords(periodRecordsChronological, sleepGoal);
  }

  ReportSummary summaryLast7Days(double sleepGoal) {
    final grouped = groupSleepRecordsByDate(_allRecords);
    final last7 = grouped.length > 7
        ? grouped.sublist(grouped.length - 7)
        : grouped;
    return ReportSummary.fromRecords(last7, sleepGoal);
  }

  (String totalLabel, String chartTitle) get periodMeta {
    final diffDays = _endDate.difference(_startDate).inDays + 1;
    switch (_preset) {
      case ReportPeriodPreset.day:
        return ('Total 1 Hari', 'Grafik Durasi Tidur (1 Hari)');
      case ReportPeriodPreset.week:
        return ('Total 7 Hari', 'Grafik Durasi Tidur (7 Hari)');
      case ReportPeriodPreset.month:
        final m = DateFormatters.shortMonth(_startDate);
        return ('Total $m', 'Grafik Durasi Tidur ($m)');
      case ReportPeriodPreset.year:
        return (
          'Total ${_startDate.year}',
          'Grafik Durasi Tidur (${_startDate.year})',
        );
      case ReportPeriodPreset.all:
        return ('Total Durasi', 'Grafik Durasi Tidur (Semua)');
      case ReportPeriodPreset.custom:
        return (
          'Total $diffDays Hari',
          'Grafik Durasi Tidur (${DateFormatters.formatShortDotDate(_startDate)}-${DateFormatters.formatShortDotDate(_endDate)})',
        );
    }
  }
}
