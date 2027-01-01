import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/active_sleep_session.dart';
import 'package:sleeply/models/app_settings.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/providers/sleep_session_provider.dart';
import 'package:sleeply/services/audio_service.dart';
import 'package:sleeply/services/device_admin_service.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';
import 'package:sleeply/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const schedule = SleepSchedule(
    id: 'sch-ujian',
    label: 'Jadwal Ujian',
    bedtime: '01:35',
    waketime: '05:10',
    days: ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'],
    sleepMusicId: 'itn-1',
    wakeMusicId: 'alarm-1',
    active: true,
  );

  late LocalCacheService cache;
  late SleepSessionProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = await LocalCacheService.create();
    final itunes = ItunesService(cache);
    provider = SleepSessionProvider(
      cache,
      SleepAudioService(itunes),
      DeviceAdminService(),
      NotificationService(),
    );
  });

  tearDown(() {
    provider.dispose();
  });

  test(
    'Jam mulai baru menimpa sisa sesi lama dan jam bangun tidak langsung menutup tidur',
    () async {
      // Sisa sesi lama (mis. 23:40) yang tidak boleh diwariskan.
      await cache.saveActiveSession(
        ActiveSleepSession(
          active: true,
          startTimeMs: DateTime(2025, 12, 31, 23, 40).millisecondsSinceEpoch,
          bedtime: '22:30',
          waketime: '05:30',
          scheduleId: 'sch-lama',
        ),
      );

      final entered = await provider.enterSleepLock(
        activeSchedule: schedule,
        settings: const AppSettings(),
        onRequestAdminPermission: () async => true,
        startAt: DateTime(2026, 1, 1, 1, 35),
      );
      expect(entered, isTrue);
      expect(
        provider.activeSession!.startTimeMs,
        DateTime(2026, 1, 1, 1, 35).millisecondsSinceEpoch,
      );

      // Tepat jam bangun 05:10: lepas kunci, pindah ke pending, JANGAN catat
      // selesai tidur dulu.
      await provider.handleWakeTimeArrived(
        settings: const AppSettings(wakeAlarmEnabled: false),
        activeSchedule: schedule,
        onAutoStoppedUnattended: () {},
        reachedAt: DateTime(2026, 1, 1, 5, 10),
      );

      expect(provider.activeSession, isNull);
      expect(provider.pendingSleep, isNotNull);
      expect(provider.pendingSleep!.startTimeMs,
          DateTime(2026, 1, 1, 1, 35).millisecondsSinceEpoch);
      expect(provider.pendingSleep!.wakeTargetMs,
          DateTime(2026, 1, 1, 5, 10).millisecondsSinceEpoch);
      expect(provider.pendingSleep!.wakeLimitMs,
          DateTime(2026, 1, 1, 5, 25).millisecondsSinceEpoch);
      expect(provider.lastWakeRecord, isNull);
      expect(provider.isWakeAlarmOpen, isFalse);
      expect(cache.getPendingSleep(), isNotNull);
      expect(cache.getActiveSession(), isNull);

      // Pengguna baru membuka HP jam 07:18: catat selesai tidur 01:35 - 07:18
      // = 5j 43m, dan karena sudah lewat batas 05:25 jangan bunyikan alarm.
      final record = await provider.finalizePendingSleepOnUserPresent(
        settings: const AppSettings(wakeAlarmEnabled: true),
        activeSchedule: schedule,
        onAutoStoppedUnattended: () {},
        presentAt: DateTime(2026, 1, 1, 7, 18),
      );

      expect(record, isNotNull);
      expect(record!.bedtime, '01:35');
      expect(record.waketime, '07:18');
      expect(record.durationLabel, '5j 43m');
      expect(provider.pendingSleep, isNull);
      expect(cache.getPendingSleep(), isNull);
      expect(provider.isWakeAlarmOpen, isFalse);
      expect(provider.isWakeSummaryOpen, isTrue);
      expect(provider.lastWakeRecord!.durationLabel, '5j 43m');
    },
  );

  test(
    'Membuka HP dalam batas alarm mencatat waktu selesai saat unlock, bukan jam bangun',
    () async {
      await provider.enterSleepLock(
        activeSchedule: schedule,
        settings: const AppSettings(),
        onRequestAdminPermission: () async => true,
        startAt: DateTime(2026, 1, 1, 1, 35),
      );

      await provider.handleWakeTimeArrived(
        settings: const AppSettings(wakeAlarmEnabled: false),
        activeSchedule: schedule,
        onAutoStoppedUnattended: () {},
        reachedAt: DateTime(2026, 1, 1, 5, 10),
      );
      expect(provider.pendingSleep, isNotNull);
      expect(provider.lastWakeRecord, isNull);

      // HP baru dibuka 05:13 (masih dalam batas 05:25): selesai tidur 05:13.
      final record = await provider.finalizePendingSleepOnUserPresent(
        settings: const AppSettings(wakeAlarmEnabled: false),
        activeSchedule: schedule,
        onAutoStoppedUnattended: () {},
        presentAt: DateTime(2026, 1, 1, 5, 13),
      );

      expect(record, isNotNull);
      expect(record!.bedtime, '01:35');
      expect(record.waketime, '05:13');
      expect(record.durationLabel, '3j 38m');
      expect(provider.pendingSleep, isNull);
      expect(provider.isWakeAlarmOpen, isFalse);
      expect(provider.isWakeSummaryOpen, isTrue);
    },
  );
}
