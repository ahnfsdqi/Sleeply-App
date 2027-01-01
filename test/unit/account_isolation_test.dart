import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/sleep_notification_log.dart';
import 'package:sleeply/models/sleep_record.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/providers/notification_log_provider.dart';
import 'package:sleeply/providers/report_provider.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/local_cache_service.dart';
import 'package:sleeply/services/notification_service.dart';

void main() {
  group('Isolasi data per akun', () {
    late LocalCacheService cache;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      cache = LocalCacheService(await SharedPreferences.getInstance());
    });

    test('cache jadwal, riwayat, dan log notifikasi terpisah per UID',
        () async {
      final scheduleA = SleepSchedule(
        id: 'sch-a',
        label: 'Jadwal A',
        bedtime: '22:00',
        waketime: '05:00',
        days: const ['Sen'],
        sleepMusicId: 'itn-1',
        wakeMusicId: 'alarm-1',
        active: true,
      );
      final scheduleB = scheduleA.copyWith(id: 'sch-b', label: 'Jadwal B');
      await cache.saveSchedules('uid-a', [scheduleA]);
      await cache.saveSchedules('uid-b', [scheduleB]);

      expect(cache.getSchedules('uid-a').single.id, 'sch-a');
      expect(cache.getSchedules('uid-b').single.id, 'sch-b');
      expect(cache.getSchedules('uid-c'), isEmpty);

      final recordA = SleepRecord(
        id: 'rec-a',
        timestamp: 1000,
        dateLabel: '1 Jan',
        shortDay: 'Sen',
        bedtime: '22:00',
        waketime: '05:00',
        durationHours: 7,
        durationLabel: '7j 0m',
      );
      await cache.saveHistory('uid-a', [recordA]);
      expect(cache.getHistory('uid-a'), hasLength(1));
      expect(cache.getHistory('uid-b'), isEmpty);

      final logsB = NotificationLogProvider(cache, initialUid: 'uid-b');
      await logsB.logSleepLockOn(startTime: DateTime(2026, 12, 29, 22, 30));

      expect(cache.getNotificationLogs('uid-a'), isEmpty);
      expect(cache.getNotificationLogs('uid-b'), hasLength(1));
      expect(cache.getNotificationLogs('uid-c'), isEmpty);

      final logsA = NotificationLogProvider(cache, initialUid: 'uid-a');
      expect(logsA.logs, isEmpty);
    });

    test('resetMemory mengosongkan log di memori tanpa menghapus cache UID',
        () async {
      final provider = NotificationLogProvider(cache, initialUid: 'uid-a');
      await provider.logSleepLockOn(startTime: DateTime(2026, 12, 29, 22, 30));
      expect(provider.logs, hasLength(1));

      provider.resetMemory();
      expect(provider.logs, isEmpty);
      expect(provider.uid, isNull);

      provider.loadForUser('uid-a');
      expect(provider.logs, hasLength(1));

      provider.loadForUser('uid-b');
      expect(provider.logs, isEmpty);
    });
  });

  group('Dedupe log Sleep Lock aktif', () {
    late LocalCacheService cache;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      cache = LocalCacheService(await SharedPreferences.getInstance());
    });

    test('dua event aktif dengan menit mulai sama hanya dicatat sekali',
        () async {
      final provider = NotificationLogProvider(cache);
      final start = DateTime(2026, 12, 29, 17, 23, 5);

      await provider.logSleepLockOn(startTime: start);
      await provider.logSleepLockOn(
        startTime: DateTime(2026, 12, 29, 17, 23, 59),
      );

      expect(provider.logs, hasLength(1));
      expect(provider.logs.single.type, SleepNotificationType.sleepLockOn);

      await provider.logSleepLockOn(
        startTime: DateTime(2026, 12, 29, 17, 24),
      );
      expect(provider.logs, hasLength(2));
    });

    test('log pengingat tidur tercatat dengan teks yang benar dan tidak ganda',
        () async {
      final provider = NotificationLogProvider(cache);
      final at = DateTime(2026, 12, 29, 17, 18);
      await provider.logBedtimeReminder(
        reminderMinutes: 5,
        bedtime: '17:23',
        at: at,
      );
      await provider.logBedtimeReminder(
        reminderMinutes: 5,
        bedtime: '17:23',
        at: at.add(const Duration(seconds: 20)),
      );

      expect(provider.logs, hasLength(1));
      final log = provider.logs.single;
      expect(log.type, SleepNotificationType.bedtimeReminder);
      expect(
        log.message,
        'Pengingat Tidur • Sleep Lock akan aktif dalam 5 menit (17:23)',
      );
      expect(log.statusLabel, 'Pengingat');
    });

    test('format pesan pengingat sama dengan yang dijadwalkan native', () {
      expect(
        NotificationService.bedtimeReminderMessage(
          reminderMinutes: 5,
          bedtime: '17:23',
        ),
        'Pengingat Tidur • Sleep Lock akan aktif dalam 5 menit (17:23)',
      );
    });
  });

  group('Laporan tidur kosong', () {
    late LocalCacheService cache;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      cache = LocalCacheService(await SharedPreferences.getInstance());
    });

    test('hasData false saat belum ada catatan dan true setelah ditambah',
        () {
      final provider = ReportProvider(FirestoreService(cache));
      expect(provider.hasData, isFalse);
      expect(provider.hasPeriodData, isFalse);
      expect(provider.summaryForPeriod(8).totalDays, 0);

      provider.addLocalRecord(
        SleepRecord(
          id: 'rec-1',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          dateLabel: 'Hari ini',
          shortDay: 'Sen',
          bedtime: '22:00',
          waketime: '05:00',
          durationHours: 7,
          durationLabel: '7j 0m',
        ),
      );
      expect(provider.hasData, isTrue);
      provider.resetToWeek();
      expect(provider.hasPeriodData, isTrue);

      provider.reset();
      expect(provider.hasData, isFalse);
      expect(provider.hasPeriodData, isFalse);
    });
  });
}
