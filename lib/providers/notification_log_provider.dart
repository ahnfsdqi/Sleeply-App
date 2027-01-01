import 'package:flutter/foundation.dart';

import '../models/sleep_notification_log.dart';
import '../services/local_cache_service.dart';
import '../utils/date_formatters.dart';

class NotificationLogProvider extends ChangeNotifier {
  NotificationLogProvider(this._cache, {String? initialUid = 'local-user'})
      : _uid = initialUid {
    _loadFromCache();
  }

  final LocalCacheService _cache;
  String? _uid;
  List<SleepNotificationLog> _logs = [];

  List<SleepNotificationLog> get logs => List.unmodifiable(_logs);

  String? get uid => _uid;

  bool get hasUnread => _logs.any((log) => !log.isRead);

  int get unreadCount => _logs.where((log) => !log.isRead).length;

  void _loadFromCache() {
    final uid = _uid;
    _logs = uid == null ? [] : _cache.getNotificationLogs(uid);
  }

  /// Memuat riwayat notifikasi milik akun [uid]. Log akun lain tidak pernah
  /// ikut terbaca karena seluruh key penyimpanan terikat UID.
  void loadForUser(String uid) {
    _uid = uid.trim().isEmpty ? 'local-user' : uid.trim();
    _loadFromCache();
    notifyListeners();
  }

  /// Mengosongkan state memori saat logout/ganti akun tanpa menghapus data
  /// tersimpan milik akun sebelumnya.
  void resetMemory() {
    _uid = null;
    _logs = [];
    notifyListeners();
  }

  bool _sameMinute(int aMs, int bMs) {
    final a = DateTime.fromMillisecondsSinceEpoch(aMs);
    final b = DateTime.fromMillisecondsSinceEpoch(bMs);
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day &&
        a.hour == b.hour &&
        a.minute == b.minute;
  }

  bool _isDuplicate({
    required SleepNotificationType type,
    required String message,
    required int timestampMs,
  }) {
    if (type == SleepNotificationType.sleepLockOn) {
      // Event "Sleep Lock aktif" dengan menit mulai yang sama tidak boleh
      // tercatat dua kali (mis. pemicu native + timer Flutter).
      return _logs.any(
        (log) =>
            log.type == SleepNotificationType.sleepLockOn &&
            _sameMinute(log.timestampMs, timestampMs),
      );
    }
    if (type == SleepNotificationType.bedtimeReminder) {
      return _logs.any(
        (log) =>
            log.type == SleepNotificationType.bedtimeReminder &&
            log.message == message &&
            _sameMinute(log.timestampMs, timestampMs),
      );
    }
    return false;
  }

  Future<void> _append({
    required SleepNotificationType type,
    required String message,
    required DateTime timestamp,
  }) async {
    final uid = _uid;
    if (uid == null) return;
    final timestampMs = timestamp.millisecondsSinceEpoch;
    if (_isDuplicate(type: type, message: message, timestampMs: timestampMs)) {
      return;
    }
    final log = SleepNotificationLog(
      id: 'notif-${timestamp.microsecondsSinceEpoch}-${type.name}',
      type: type,
      message: message,
      timestampMs: timestampMs,
    );
    _logs = [log, ..._logs];
    await _cache.saveNotificationLogs(uid, _logs);
    notifyListeners();
  }

  Future<void> logSleepLockOn({DateTime? startTime}) async {
    final at = startTime ?? DateTime.now();
    await _append(
      type: SleepNotificationType.sleepLockOn,
      message: 'Sleep Lock aktif • mulai ${DateFormatters.formatHHMM(at)}',
      timestamp: at,
    );
  }

  Future<void> logSleepLockCompleted({
    required int durationMinutes,
    DateTime? finishedAt,
  }) async {
    final at = finishedAt ?? DateTime.now();
    await _append(
      type: SleepNotificationType.sleepLockCompleted,
      message:
          'Sesi Sleep Lock selesai • Durasi ${DateFormatters.formatMinsToHM(durationMinutes)}',
      timestamp: at,
    );
  }

  Future<void> logSleepLockCancelled({
    required int durationMinutes,
    required bool recordedAsSleep,
    DateTime? finishedAt,
    String? customMessage,
  }) async {
    final at = finishedAt ?? DateTime.now();
    final durationLabel = DateFormatters.formatMinsToHM(durationMinutes);
    final message = customMessage ??
        (recordedAsSleep
            ? 'Sesi Sleep Lock dibatalkan • Durasi $durationLabel (dicatat sebagai tidur)'
            : 'Sesi Sleep Lock dibatalkan ($durationLabel • tidak dicatat sebagai tidur)');
    await _append(
      type: SleepNotificationType.sleepLockCancelled,
      message: message,
      timestamp: at,
    );
  }

  /// Menambahkan log pengingat "Pengingat Tidur • Sleep Lock akan aktif
  /// dalam X menit (HH:mm)" saat alarm pengingat native/terjadwal berbunyi.
  Future<void> logBedtimeReminder({
    int? reminderMinutes,
    String? bedtime,
    String? message,
    DateTime? at,
  }) async {
    final timestamp = at ?? DateTime.now();
    final text = (message != null && message.trim().isNotEmpty)
        ? message.trim()
        : 'Pengingat Tidur • Sleep Lock akan aktif dalam '
            '${reminderMinutes ?? 0} menit (${bedtime ?? '--:--'})';
    await _append(
      type: SleepNotificationType.bedtimeReminder,
      message: text,
      timestamp: timestamp,
    );
  }

  Future<void> markAllRead() async {
    final uid = _uid;
    if (uid == null || !hasUnread) return;
    _logs = [
      for (final log in _logs) log.copyWith(isRead: true),
    ];
    await _cache.saveNotificationLogs(uid, _logs);
    notifyListeners();
  }

  Future<void> deleteLog(String logId) async {
    final uid = _uid;
    if (uid == null) return;
    final before = _logs.length;
    _logs = _logs.where((log) => log.id != logId).toList();
    if (_logs.length == before) return;
    if (_logs.isEmpty) {
      await _cache.clearNotificationLogs(uid);
    } else {
      await _cache.saveNotificationLogs(uid, _logs);
    }
    notifyListeners();
  }

  Future<void> clearHistory() async {
    final uid = _uid;
    _logs = [];
    if (uid != null) {
      await _cache.clearNotificationLogs(uid);
    }
    notifyListeners();
  }
}
