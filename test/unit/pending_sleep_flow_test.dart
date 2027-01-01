import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/active_sleep_session.dart';
import 'package:sleeply/models/app_settings.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/providers/history_provider.dart';
import 'package:sleeply/providers/report_provider.dart';
import 'package:sleeply/providers/sleep_session_provider.dart';
import 'package:sleeply/services/audio_service.dart';
import 'package:sleeply/services/device_admin_service.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';

import '../support/fake_just_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  final fakePlatform = FakeJustAudioPlatform();
  late Directory tempDir;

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
  late HistoryProvider history;
  late ReportProvider report;
  late SleepSessionProvider provider;

  setUpAll(() async {
    JustAudioPlatform.instance = fakePlatform;
    tempDir = await Directory.systemTemp.createTemp('sleeply_pending_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getTemporaryDirectory') return tempDir.path;
      return null;
    });
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  setUp(() async {
    fakePlatform.reset();
    SharedPreferences.setMockInitialValues({});
    cache = await LocalCacheService.create();
    final firestore = FirestoreService(cache);
    history = HistoryProvider(firestore);
    report = ReportProvider(firestore);
    final itunes = ItunesService(cache);
    provider = SleepSessionProvider(
      cache,
      SleepAudioService(itunes),
      DeviceAdminService(),
    );
  });

  tearDown(() async {
    provider.dispose();
    await pumpEventQueue(times: 10);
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
      // selesai tidur dulu, dan layar alarm penuh langsung terbuka.
      await provider.handleWakeTimeArrived(
        settings: const AppSettings(),
        activeSchedule: schedule,
        reachedAt: DateTime(2026, 1, 1, 5, 10),
      );
      await pumpEventQueue(times: 20);

      expect(provider.activeSession, isNull);
      expect(provider.pendingSleep, isNotNull);
      expect(provider.pendingSleep!.startTimeMs,
          DateTime(2026, 1, 1, 1, 35).millisecondsSinceEpoch);
      expect(provider.pendingSleep!.wakeTargetMs,
          DateTime(2026, 1, 1, 5, 10).millisecondsSinceEpoch);
      expect(provider.lastWakeRecord, isNull);
      expect(provider.isWakeAlarmOpen, isTrue);
      expect(cache.getPendingSleep(), isNotNull);
      expect(cache.getActiveSession(), isNull);

      // Pengguna baru membuka HP jam 07:18: catat selesai tidur 01:35 - 07:18
      // = 5j 43m; alarm tetap berbunyi sampai "Matikan Alarm" ditekan.
      final record = await provider.finalizePendingSleepOnUserPresent(
        settings: const AppSettings(),
        activeSchedule: schedule,
        uid: 'uid-test',
        historyProvider: history,
        reportProvider: report,
        presentAt: DateTime(2026, 1, 1, 7, 18),
      );

      expect(record, isNotNull);
      expect(record!.bedtime, '01:35');
      expect(record.waketime, '07:18');
      expect(record.durationLabel, '5j 43m');
      expect(provider.pendingSleep, isNull);
      expect(cache.getPendingSleep(), isNull);
      expect(provider.isWakeAlarmOpen, isTrue);
      expect(provider.lastWakeRecord!.durationLabel, '5j 43m');

      await provider.dismissWakeAlarmAndSave(
        uid: 'uid-test',
        historyProvider: history,
        reportProvider: report,
      );
      expect(provider.isWakeAlarmOpen, isFalse);
      expect(history.records, hasLength(1));
    },
  );

  test(
    'Membuka HP sebelum Matikan Alarm mencatat waktu selesai saat unlock, bukan jam bangun',
    () async {
      await provider.enterSleepLock(
        activeSchedule: schedule,
        settings: const AppSettings(),
        onRequestAdminPermission: () async => true,
        startAt: DateTime(2026, 1, 1, 1, 35),
      );

      await provider.handleWakeTimeArrived(
        settings: const AppSettings(),
        activeSchedule: schedule,
        reachedAt: DateTime(2026, 1, 1, 5, 10),
      );
      await pumpEventQueue(times: 20);
      expect(provider.pendingSleep, isNotNull);
      expect(provider.lastWakeRecord, isNull);
      expect(provider.isWakeAlarmOpen, isTrue);

      // HP baru dibuka 05:13: selesai tidur 05:13, alarm masih berbunyi.
      final record = await provider.finalizePendingSleepOnUserPresent(
        settings: const AppSettings(),
        activeSchedule: schedule,
        presentAt: DateTime(2026, 1, 1, 5, 13),
      );

      expect(record, isNotNull);
      expect(record!.bedtime, '01:35');
      expect(record.waketime, '05:13');
      expect(record.durationLabel, '3j 38m');
      expect(provider.pendingSleep, isNull);
      expect(provider.isWakeAlarmOpen, isTrue);
    },
  );
}
