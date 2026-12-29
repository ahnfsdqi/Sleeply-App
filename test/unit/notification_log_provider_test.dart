import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/sleep_notification_log.dart';
import 'package:sleeply/providers/notification_log_provider.dart';
import 'package:sleeply/services/local_cache_service.dart';

void main() {
  group('NotificationLogProvider', () {
    late LocalCacheService cache;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      cache = LocalCacheService(await SharedPreferences.getInstance());
    });

    test('mencatat log On, Selesai, dan Dibatalkan serta menyimpannya', () async {
      final provider = NotificationLogProvider(cache);
      final start = DateTime(2026, 12, 29, 22, 30);
      final finish = DateTime(2026, 12, 30, 6, 0);

      await provider.logSleepLockOn(startTime: start);
      await provider.logSleepLockCompleted(
        durationMinutes: 450,
        finishedAt: finish,
      );
      await provider.logSleepLockCancelled(
        durationMinutes: 1,
        recordedAsSleep: false,
        finishedAt: finish,
      );

      expect(provider.logs, hasLength(3));
      expect(provider.logs[0].type, SleepNotificationType.sleepLockCancelled);
      expect(provider.logs[1].type, SleepNotificationType.sleepLockCompleted);
      expect(provider.logs[2].type, SleepNotificationType.sleepLockOn);
      expect(provider.logs[0].message, contains('tidak dicatat sebagai tidur'));
      expect(provider.logs[1].message, contains('7j 30m'));

      final persisted = NotificationLogProvider(cache);
      expect(persisted.logs, hasLength(3));
      expect(persisted.hasUnread, isTrue);
    });

    test('menghapus satu log berdasarkan id secara permanen', () async {
      final provider = NotificationLogProvider(cache);
      await provider.logSleepLockOn(startTime: DateTime(2026, 12, 29, 22, 30));
      await provider.logSleepLockCompleted(
        durationMinutes: 450,
        finishedAt: DateTime(2026, 12, 30, 6, 0),
      );
      final removedId = provider.logs.first.id;

      await provider.deleteLog(removedId);

      expect(provider.logs, hasLength(1));
      expect(provider.logs.single.type, SleepNotificationType.sleepLockOn);
      final persisted = NotificationLogProvider(cache);
      expect(persisted.logs, hasLength(1));
      expect(persisted.logs.every((log) => log.id != removedId), isTrue);
    });

    test('menandai semua log terbaca dan menghapus riwayat', () async {
      final provider = NotificationLogProvider(cache);
      await provider.logSleepLockOn(startTime: DateTime(2026, 12, 29, 22, 30));
      expect(provider.hasUnread, isTrue);
      expect(provider.unreadCount, 1);

      await provider.markAllRead();
      expect(provider.hasUnread, isFalse);
      expect(provider.unreadCount, 0);

      await provider.clearHistory();
      expect(provider.logs, isEmpty);
      expect(NotificationLogProvider(cache).logs, isEmpty);
    });
  });
}
