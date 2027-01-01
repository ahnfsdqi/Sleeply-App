import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/sleep_record.dart';
import '../services/firestore_service.dart';
import '../utils/date_formatters.dart';
import '../utils/sleep_validators.dart';

enum HistoryViewMode { list, grid, tile }

enum HistoryFilter { all, target, underGoal, thisWeek, thisMonth }

class HistoryProvider extends ChangeNotifier {
  HistoryProvider(this._firestoreService);

  final FirestoreService _firestoreService;

  final List<SleepRecord> _records = [];
  DocumentSnapshot<Map<String, dynamic>>? _lastDoc;
  bool _hasMore = true;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;

  HistoryViewMode _viewMode = HistoryViewMode.list;
  HistoryFilter _filter = HistoryFilter.all;
  String _searchQuery = '';
  String? _loadedUid;

  List<SleepRecord> get records => List.unmodifiable(_records);
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get errorMessage => _errorMessage;
  HistoryViewMode get viewMode => _viewMode;
  HistoryFilter get filter => _filter;

  /// Membersihkan seluruh state memori riwayat saat logout/ganti akun.
  void reset() {
    _records.clear();
    _lastDoc = null;
    _hasMore = true;
    _isLoading = false;
    _isLoadingMore = false;
    _errorMessage = null;
    _filter = HistoryFilter.all;
    _searchQuery = '';
    _loadedUid = null;
    notifyListeners();
  }

  Future<void> loadInitial(String uid) async {
    if (_loadedUid != uid) {
      _records.clear();
      _lastDoc = null;
      _hasMore = true;
      _filter = HistoryFilter.all;
      _searchQuery = '';
    }
    _loadedUid = uid;
    _isLoading = true;
    _errorMessage = null;
    _lastDoc = null;
    notifyListeners();
    try {
      final page = await _firestoreService.fetchHistoryPage(
        uid,
        startAfterDoc: null,
        currentOffset: 0,
      );
      _records
        ..clear()
        ..addAll(page.items);
      _lastDoc = page.lastDocument;
      _hasMore = page.hasMore;
    } catch (e) {
      _errorMessage = 'Gagal memuat riwayat tidur: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore(String uid) async {
    if (_isLoadingMore || !_hasMore) return;
    _isLoadingMore = true;
    notifyListeners();
    try {
      final page = await _firestoreService.fetchHistoryPage(
        uid,
        startAfterDoc: _lastDoc,
        currentOffset: _records.length,
      );
      for (final item in page.items) {
        if (!_records.any((r) => r.id == item.id)) {
          _records.add(item);
        }
      }
      _lastDoc = page.lastDocument;
      _hasMore = page.hasMore;
    } catch (e) {
      _errorMessage = 'Gagal memuat halaman berikutnya: $e';
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> addRecord(String uid, SleepRecord record) async {
    final durationMinutes = (record.durationHours * 60).round();
    if (!SleepValidators.isRecordableSleepSession(durationMinutes)) {
      return;
    }
    await _firestoreService.addHistoryRecord(uid, record);
    _records.insert(0, record);
    notifyListeners();
  }

  void setViewMode(HistoryViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();
  }

  void setFilter(HistoryFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  DateTime effectiveDateOf(SleepRecord item) {
    final raw = DateTime.fromMillisecondsSinceEpoch(item.timestamp);
    return SleepValidators.getEffectiveSleepDate(raw);
  }

  List<SleepRecord> filteredRecords(double sleepGoal) {
    final now = DateTime.now();
    final startToday = DateFormatters.startOfDay(now);
    final goalShort = DateFormatters.formatGoalShort(sleepGoal).toLowerCase();
    final query = _searchQuery.trim().toLowerCase();

    return _records.where((item) {
      final dateObj = effectiveDateOf(item);
      final hitTarget = !item.cancelled && item.durationHours >= sleepGoal;
      final diffDays =
          startToday.difference(DateFormatters.startOfDay(dateObj)).inDays;

      var matchFilter = true;
      switch (_filter) {
        case HistoryFilter.all:
          matchFilter = true;
          break;
        case HistoryFilter.target:
          matchFilter = hitTarget;
          break;
        case HistoryFilter.underGoal:
          matchFilter = !hitTarget;
          break;
        case HistoryFilter.thisWeek:
          matchFilter = diffDays <= 6;
          break;
        case HistoryFilter.thisMonth:
          matchFilter =
              dateObj.month == now.month && dateObj.year == now.year;
          break;
      }

      if (!matchFilter) return false;
      if (query.isEmpty) return true;

      final statusText = item.cancelled
          ? 'dibatalkan'
          : (hitTarget ? 'target tercapai' : 'di bawah $goalShort');
      final groupText =
          DateFormatters.getTimeGroupLabel(dateObj, nowOverride: now)
              .toLowerCase();

      return item.dateLabel.toLowerCase().contains(query) ||
          item.durationLabel.toLowerCase().contains(query) ||
          statusText.contains(query) ||
          groupText.contains(query);
    }).toList();
  }
}
