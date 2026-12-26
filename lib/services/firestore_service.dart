import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/sleep_record.dart';
import '../models/sleep_schedule.dart';
import 'firebase_bootstrap.dart';
import 'local_cache_service.dart';

class PaginatedHistoryResult {
  const PaginatedHistoryResult({
    required this.items,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<SleepRecord> items;
  final DocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;
}

class FirestoreService {
  FirestoreService(this._cache);

  final LocalCacheService _cache;

  static const int historyPageSize = 8;

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _schedulesCol(String uid) =>
      _db.collection('users').doc(uid).collection('schedules');

  CollectionReference<Map<String, dynamic>> _historyCol(String uid) =>
      _db.collection('users').doc(uid).collection('sleep_history');

  Future<List<SleepSchedule>> fetchSchedules(String uid) async {
    if (!FirebaseBootstrap.isAvailable) {
      return _cache.getSchedules();
    }
    try {
      final snap = await _schedulesCol(uid)
          .orderBy('updatedAtMs', descending: true)
          .get();
      if (snap.docs.isEmpty) {
        await _cache.saveSchedules(const []);
        return [];
      }
      final list = snap.docs
          .map((d) => SleepSchedule.fromJson(d.data(), docId: d.id))
          .toList();
      await _cache.saveSchedules(list);
      return list;
    } catch (_) {
      return _cache.getSchedules();
    }
  }

  Future<void> upsertSchedule(String uid, SleepSchedule schedule) async {
    final current = _cache.getSchedules();
    final idx = current.indexWhere((s) => s.id == schedule.id);
    if (idx >= 0) {
      current[idx] = schedule;
    } else {
      current.insert(0, schedule);
    }
    await _cache.saveSchedules(current);

    if (FirebaseBootstrap.isAvailable) {
      await _schedulesCol(uid).doc(schedule.id).set(schedule.toJson());
    }
  }

  Future<void> deleteSchedule(String uid, String scheduleId) async {
    final current =
        _cache.getSchedules().where((s) => s.id != scheduleId).toList();
    await _cache.saveSchedules(current);

    if (FirebaseBootstrap.isAvailable) {
      await _schedulesCol(uid).doc(scheduleId).delete();
    }
  }

  /// Mengambil riwayat tidur dengan pagination Firestore limit(8) + startAfterDocument.
  Future<PaginatedHistoryResult> fetchHistoryPage(
    String uid, {
    DocumentSnapshot<Map<String, dynamic>>? startAfterDoc,
    int currentOffset = 0,
  }) async {
    if (!FirebaseBootstrap.isAvailable) {
      final all = _cache.getHistory()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      final slice = all.skip(currentOffset).take(historyPageSize).toList();
      final hasMore = currentOffset + slice.length < all.length;
      return PaginatedHistoryResult(
        items: slice,
        lastDocument: null,
        hasMore: hasMore,
      );
    }

    try {
      Query<Map<String, dynamic>> query = _historyCol(uid)
          .orderBy('timestamp', descending: true)
          .limit(historyPageSize);

      if (startAfterDoc != null) {
        query = query.startAfterDocument(startAfterDoc);
      }

      final snap = await query.get();
      if (snap.docs.isEmpty && startAfterDoc == null) {
        return const PaginatedHistoryResult(
          items: [],
          lastDocument: null,
          hasMore: false,
        );
      }

      final items = snap.docs
          .map((d) => SleepRecord.fromJson(d.data(), docId: d.id))
          .toList();
      final lastDoc = snap.docs.isNotEmpty ? snap.docs.last : null;
      return PaginatedHistoryResult(
        items: items,
        lastDocument: lastDoc,
        hasMore: snap.docs.length == historyPageSize,
      );
    } catch (_) {
      final all = _cache.getHistory()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      final slice = all.skip(currentOffset).take(historyPageSize).toList();
      return PaginatedHistoryResult(
        items: slice,
        lastDocument: null,
        hasMore: currentOffset + slice.length < all.length,
      );
    }
  }

  Future<List<SleepRecord>> fetchAllHistoryForReport(String uid) async {
    if (!FirebaseBootstrap.isAvailable) {
      return _cache.getHistory()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }
    try {
      final snap = await _historyCol(uid)
          .orderBy('timestamp', descending: true)
          .get();
      if (snap.docs.isEmpty) return _cache.getHistory();
      final list = snap.docs
          .map((d) => SleepRecord.fromJson(d.data(), docId: d.id))
          .toList();
      await _cache.saveHistory(list);
      return list;
    } catch (_) {
      return _cache.getHistory();
    }
  }

  Future<void> addHistoryRecord(String uid, SleepRecord record) async {
    final current = _cache.getHistory();
    current.insert(0, record);
    await _cache.saveHistory(current);

    if (FirebaseBootstrap.isAvailable) {
      await _historyCol(uid).doc(record.id).set(record.toJson());
    }
  }

  Future<void> updateHistoryRecord(String uid, SleepRecord record) async {
    final current = _cache.getHistory();
    final idx = current.indexWhere((r) => r.id == record.id);
    if (idx >= 0) {
      current[idx] = record;
    }
    await _cache.saveHistory(current);

    if (FirebaseBootstrap.isAvailable) {
      await _historyCol(uid).doc(record.id).set(record.toJson());
    }
  }

  Future<void> deleteHistoryRecord(String uid, String recordId) async {
    final current =
        _cache.getHistory().where((r) => r.id != recordId).toList();
    await _cache.saveHistory(current);

    if (FirebaseBootstrap.isAvailable) {
      await _historyCol(uid).doc(recordId).delete();
    }
  }
}
