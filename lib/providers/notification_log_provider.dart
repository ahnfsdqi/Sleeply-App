import 'package:flutter/foundation.dart';

import '../models/sleep_notification_log.dart';
import '../services/local_cache_service.dart';
import '../utils/date_formatters.dart';

class NotificationLogProvider extends ChangeNotifier {
  NotificationLogProvider(this._cache)
      : _logs = _cache.getNotificationLogs();

  final LocalCacheService _cache;
  List<SleepNotificationLog> _logs;

  List<SleepNotificationLog> get logs => List.unmodifiable(_logs);

  bool get hasUnread => _logs.any((log) => !log.isRead);

  int get unreadCount => _logs.where((log) => !log.isRead).length;

  Future<void> _append({
    required SleepNotificationType type,
    required String message,
    required DateTime timestamp,
  }) async {
    final log = SleepNotificationLog(
      id: 'notif-${timestamp.microsecondsSinceEpoch}',
      type: type,
      message: message,
      timestampMs: timestamp.millisecondsSinceEpoch,
    );
    _logs = [log, ..._logs];
    await _cache.saveNotificationLogs(_logs);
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

  Future<void> markAllRead() async {
    if (!hasUnread) return;
    _logs = [
      for (final log in _logs) log.copyWith(isRead: true),
    ];
    await _cache.saveNotificationLogs(_logs);
    notifyListeners();
  }

  Future<void> deleteLog(String logId) async {
    final before = _logs.length;
    _logs = _logs.where((log) => log.id != logId).toList();
    if (_logs.length == before) return;
    if (_logs.isEmpty) {
      await _cache.clearNotificationLogs();
    } else {
      await _cache.saveNotificationLogs(_logs);
    }
    notifyListeners();
  }

  Future<void> clearHistory() async {
    _logs = [];
    await _cache.clearNotificationLogs();
    notifyListeners();
  }
}
