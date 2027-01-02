import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/app_settings.dart';
import 'package:sleeply/models/sleep_notification_log.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/providers/history_provider.dart';
import 'package:sleeply/providers/notification_log_provider.dart';
import 'package:sleeply/providers/report_provider.dart';
import 'package:sleeply/providers/sleep_session_provider.dart';
import 'package:sleeply/services/audio_service.dart';
import 'package:sleeply/services/device_admin_service.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';
import 'package:sleeply/utils/date_formatters.dart';

import '../support/fake_just_audio.dart';
import '../support/fake_local_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const deviceChannel = MethodChannel('id.ac.unida.sleeply/device_admin');
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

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

  final fakePlatform = FakeJustAudioPlatform();
  late Directory tempDir;
  late List<MethodCall> deviceCalls;
  late FakeLocalNotificationsPlugin fakePlugin;
  late LocalCacheService cache;
  late NotificationLogProvider logs;
  late FirestoreService firestore;
  late HistoryProvider history;
  late ReportProvider report;
  late SleepAudioService audioService;
  late SleepSessionProvider provider;

  Map<String, dynamic> wakeAlarmArgs() {
    final call = deviceCalls.lastWhere(
      (call) => call.method == 'scheduleWakeAlarm',
    );
    return Map<String, dynamic>.from(call.arguments as Map);
  }

  setUpAll(() async {
    JustAudioPlatform.instance = fakePlatform;
    tempDir = await Directory.systemTemp.createTemp('sleeply_session_test_');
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
    deviceCalls = [];
    fakePlugin = FakeLocalNotificationsPlugin();
    FlutterLocalNotificationsPlatform.instance = fakePlugin;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deviceChannel, (call) async {
      deviceCalls.add(call);
      switch (call.method) {
        case 'isOverlayPermissionGranted':
        case 'isAdminActive':
        case 'requestAdminPermission':
        case 'enableKioskLock':
        case 'disableKioskLock':
          return true;
        default:
          return null;
      }
    });

    SharedPreferences.setMockInitialValues({});
    cache = await LocalCacheService.create();
    logs = NotificationLogProvider(cache, initialUid: 'uid-test');
    firestore = FirestoreService(cache);
    history = HistoryProvider(firestore);
    report = ReportProvider(firestore);

    final itunes = ItunesService(cache);
    audioService = SleepAudioService(itunes);
    provider = SleepSessionProvider(
      cache,
      audioService,
      DeviceAdminService(),
      notificationLogs: logs,
    );
  });

  tearDown(() async {
    provider.dispose();
    audioService.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deviceChannel, null);
    await pumpEventQueue(times: 10);
  });

  group('Masuk Sleep Lock & jadwal alarm bangun native', () {
    test(
      'enterSleepLock mengunci kiosk, menjadwalkan alarm bangun sekali, dan mencatat log per UID',
      () async {
        final entered = await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: const AppSettings(deviceAdmin: true),
          onRequestAdminPermission: () async => true,
          startAt: DateTime(2026, 1, 1, 1, 35),
        );

        expect(entered, isTrue);
        expect(provider.isSleepLockOpen, isTrue);
        expect(provider.activeSession, isNotNull);
        expect(
          provider.activeSession!.startTimeMs,
          DateTime(2026, 1, 1, 1, 35).millisecondsSinceEpoch,
        );
        expect(provider.activeSession!.bedtime, '01:35');
        expect(provider.activeSession!.waketime, '05:10');
        expect(provider.activeSession!.scheduleId, 'sch-ujian');
        expect(cache.getActiveSession(), isNotNull);
        expect(cache.getPendingSleep(), isNull);

        expect(
          deviceCalls.map((call) => call.method).toList(),
          containsAllInOrder([
            'setSleepLockActive',
            'enableKioskLock',
            'scheduleWakeAlarm',
          ]),
        );
        final lockCall = deviceCalls.firstWhere(
          (call) => call.method == 'setSleepLockActive',
        );
        expect(lockCall.arguments, {'active': true});

        final wakeArgs = wakeAlarmArgs();
        expect(
          wakeArgs['triggerAtMs'],
          DateTime(2026, 1, 1, 5, 10).millisecondsSinceEpoch,
        );
        expect(
          wakeArgs['startTimeMs'],
          DateTime(2026, 1, 1, 1, 35).millisecondsSinceEpoch,
        );
        expect(wakeArgs['scheduleId'], 'sch-ujian');
        expect(wakeArgs['scheduleTitle'], 'Jadwal Ujian');
        expect(wakeArgs['bedtime'], '01:35');
        expect(wakeArgs['waketime'], '05:10');
        // Tidak ada lagi batas pengulangan/snooze yang dikirim ke native.
        expect(wakeArgs.containsKey('wakeLimitMs'), isFalse);

        expect(logs.logs, hasLength(1));
        expect(logs.logs.single.type, SleepNotificationType.sleepLockOn);
        expect(logs.logs.single.message, 'Sleep Lock aktif • mulai 01:35');
        expect(cache.getNotificationLogs('uid-test'), hasLength(1));
        expect(cache.getNotificationLogs('uid-lain'), isEmpty);
        expect(NotificationLogProvider(cache, initialUid: 'uid-lain').logs, isEmpty);
      },
    );

    test('resetForAccount membersihkan sesi, pending, dan cache', () async {
      await provider.enterSleepLock(
        activeSchedule: schedule,
        settings: const AppSettings(deviceAdmin: true),
        onRequestAdminPermission: () async => true,
        startAt: DateTime(2026, 1, 1, 1, 35),
      );
      await provider.handleWakeTimeArrived(
        settings: const AppSettings(deviceAdmin: true),
        activeSchedule: schedule,
        reachedAt: DateTime(2026, 1, 1, 5, 10),
      );
      expect(provider.pendingSleep, isNotNull);

      deviceCalls.clear();
      await provider.resetForAccount();

      expect(provider.activeSession, isNull);
      expect(provider.pendingSleep, isNull);
      expect(provider.isSleepLockOpen, isFalse);
      expect(provider.lastWakeRecord, isNull);
      expect(cache.getActiveSession(), isNull);
      expect(cache.getPendingSleep(), isNull);
      expect(
        deviceCalls.map((call) => call.method),
        contains('clearPendingSleep'),
      );
    });
  });

  group('Pembatalan manual dengan durasi aktual', () {
    test(
      'pembatalan < 15 menit tidak dicatat sebagai tidur maupun riwayat/laporan',
      () async {
        final start = DateTime.now().subtract(const Duration(minutes: 10));
        await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: const AppSettings(deviceAdmin: true),
          onRequestAdminPermission: () async => true,
          startAt: start,
        );
        deviceCalls.clear();

        final record = await provider.cancelSessionWithActualDuration(
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
        );

        expect(record, isNull);
        expect(history.records, isEmpty);
        expect(report.hasData, isFalse);
        expect(report.periodRecordsChronological, isEmpty);
        expect(cache.getHistory('uid-test'), isEmpty);
        expect(cache.getActiveSession(), isNull);
        expect(cache.getPendingSleep(), isNull);
        expect(provider.activeSession, isNull);
        expect(provider.isSleepLockOpen, isFalse);

        final methods = deviceCalls.map((call) => call.method).toList();
        expect(methods, contains('setSleepLockActive'));
        expect(methods, contains('disableKioskLock'));
        expect(methods, contains('cancelWakeAlarm'));
        expect(methods, contains('clearPendingSleep'));
        final unlockCall = deviceCalls.firstWhere(
          (call) => call.method == 'setSleepLockActive',
        );
        expect(unlockCall.arguments, {'active': false});

        expect(logs.logs, hasLength(2));
        final cancelLog = logs.logs.first;
        expect(cancelLog.type, SleepNotificationType.sleepLockCancelled);
        expect(cancelLog.message, contains('0j 10m'));
        expect(cancelLog.message, contains('tidak dicatat sebagai tidur'));
        expect(cache.getNotificationLogs('uid-test'), hasLength(2));
      },
    );

    test(
      'pembatalan >= 15 menit dicatat sebagai riwayat tidur berstatus dibatalkan (cancelled)',
      () async {
        final start = DateTime.now().subtract(const Duration(minutes: 20));
        await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: const AppSettings(deviceAdmin: true),
          onRequestAdminPermission: () async => true,
          startAt: start,
        );

        final record = await provider.cancelSessionWithActualDuration(
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
        );

        expect(record, isNotNull);
        expect(record!.cancelled, isTrue);
        expect(record.durationLabel, '0j 20m');
        expect(record.bedtime, DateFormatters.formatHHMM(start));
        expect(history.records, hasLength(1));
        expect(history.records.single.id, record.id);
        expect(report.hasData, isTrue);
        expect(report.periodRecordsChronological, hasLength(1));
        expect(report.periodRecordsChronological.single.cancelled, isTrue);
        final cached = cache.getHistory('uid-test');
        expect(cached, hasLength(1));
        expect(cached.single.cancelled, isTrue);
        expect(cache.getHistory('uid-lain'), isEmpty);
        expect(provider.activeSession, isNull);
        expect(provider.isSleepLockOpen, isFalse);

        final cancelLog = logs.logs.first;
        expect(cancelLog.type, SleepNotificationType.sleepLockCancelled);
        expect(cancelLog.message, contains('0j 20m'));
        expect(cancelLog.message, contains('dicatat sebagai tidur'));
      },
    );
  });

  group('Jam bangun, alarm, dan finalisasi saat HP dibuka', () {
    const alarmSettings = AppSettings(deviceAdmin: true);

    test(
      'jam bangun membuka kunci, memindahkan sesi ke pending, dan memutar alarm loop sampai dimatikan',
      () async {
        await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: alarmSettings,
          onRequestAdminPermission: () async => true,
          startAt: DateTime(2026, 1, 1, 1, 35),
        );
        deviceCalls.clear();

        final result = await provider.handleWakeTimeArrived(
          settings: alarmSettings,
          activeSchedule: schedule,
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
          reachedAt: DateTime(2026, 1, 1, 5, 10),
        );
        await pumpEventQueue(times: 30);

        expect(result, isNull);
        expect(provider.activeSession, isNull);
        expect(provider.pendingSleep, isNotNull);
        expect(
          provider.pendingSleep!.wakeTargetMs,
          DateTime(2026, 1, 1, 5, 10).millisecondsSinceEpoch,
        );
        expect(provider.lastWakeRecord, isNull);
        expect(history.records, isEmpty);

        final methods = deviceCalls.map((call) => call.method).toList();
        expect(methods, containsAll([
          'setSleepLockActive',
          'disableKioskLock',
          'cancelWakeAlarm',
          'savePendingSleep',
        ]));
        expect(
          deviceCalls.firstWhere((c) => c.method == 'setSleepLockActive').arguments,
          {'active': false},
        );
        expect(cache.getPendingSleep(), isNotNull);
        expect(cache.getActiveSession(), isNull);

        expect(provider.isWakeAlarmOpen, isTrue);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isTrue);
        final player = fakePlatform.lastPlayer!;
        expect(player.loopMode, LoopModeMessage.one);
        expect(player.playCalls, 1);
        expect(player.volumeHistory, contains(1.0));

        // Trigger ganda (timer Flutter + alarm native) tidak boleh menutup
        // layar alarm atau menghentikan nada loop.
        await provider.handleWakeTimeArrived(
          settings: alarmSettings,
          activeSchedule: schedule,
          reachedAt: DateTime(2026, 1, 1, 5, 10),
        );
        await pumpEventQueue(times: 20);
        expect(provider.isWakeAlarmOpen, isTrue);
        expect(provider.pendingSleep, isNotNull);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isTrue);
        expect(fakePlatform.lastPlayer!.loopMode, LoopModeMessage.one);
        expect(fakePlatform.lastPlayer!.playCalls, 1);
      },
    );

    test(
      'finalizePendingSleepOnUserPresent mencatat waktu unlock dan idempoten terhadap panggilan ganda',
      () async {
        await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: alarmSettings,
          onRequestAdminPermission: () async => true,
          startAt: DateTime(2026, 1, 1, 1, 35),
        );
        await provider.handleWakeTimeArrived(
          settings: alarmSettings,
          activeSchedule: schedule,
          reachedAt: DateTime(2026, 1, 1, 5, 10),
        );
        await pumpEventQueue(times: 30);

        final record = await provider.finalizePendingSleepOnUserPresent(
          settings: alarmSettings,
          activeSchedule: schedule,
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
          presentAt: DateTime(2026, 1, 1, 5, 13),
        );

        expect(record, isNotNull);
        expect(record!.bedtime, '01:35');
        expect(record.waketime, '05:13');
        expect(record.durationLabel, '3j 38m');
        // Waktu mulai 01:35 (sebelum cutoff 04:00) -> tanggal efektif 31 Des
        // 2025, tetapi timestamp tetap waktu mulai asli (bukan tanggal efektif)
        // agar cutoff tidak diterapkan dua kali oleh riwayat/laporan.
        expect(
          record.timestamp,
          DateTime(2026, 1, 1, 1, 35).millisecondsSinceEpoch,
        );
        expect(
          record.dateLabel,
          DateFormatters.formatRecordDateLabel(DateTime(2025, 12, 31)),
        );
        final effectiveInHistory = history.effectiveDateOf(record);
        expect(effectiveInHistory.year, 2025);
        expect(effectiveInHistory.month, 12);
        expect(effectiveInHistory.day, 31);
        report.applyPeriod(
          ReportPeriodPreset.all,
          DateTime(2025, 1, 1),
          DateTime(2026, 12, 31),
        );
        expect(report.periodRecordsChronological, hasLength(1));
        expect(
          report.periodRecordsChronological.single.dateLabel,
          DateFormatters.formatRecordDateLabel(DateTime(2025, 12, 31)),
        );
        expect(
          report.periodRecordsChronological.single.shortDay,
          DateFormatters.shortWeekday(DateTime(2025, 12, 31)),
        );
        expect(provider.pendingSleep, isNull);
        expect(provider.lastWakeRecord, record);
        expect(provider.isWakeAlarmOpen, isTrue);
        expect(history.records, hasLength(1));
        expect(cache.getHistory('uid-test'), hasLength(1));
        expect(report.hasData, isTrue);
        expect(cache.getPendingSleep(), isNull);
        expect(cache.getActiveSession(), isNull);
        expect(
          logs.logs.where(
            (log) => log.type == SleepNotificationType.sleepLockCompleted,
          ),
          hasLength(1),
        );
        expect(
          logs.logs
              .firstWhere(
                (log) => log.type == SleepNotificationType.sleepLockCompleted,
              )
              .message,
          'Sesi Sleep Lock selesai • Durasi 3j 38m',
        );

        // Panggilan kedua (mis. trigger native ganda) tidak mencatat dua kali.
        final again = await provider.finalizePendingSleepOnUserPresent(
          settings: alarmSettings,
          activeSchedule: schedule,
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
          presentAt: DateTime(2026, 1, 1, 5, 14),
        );
        expect(again, isNotNull);
        expect(again!.durationLabel, '3j 38m');
        expect(history.records, hasLength(1));
        expect(
          logs.logs.where(
            (log) => log.type == SleepNotificationType.sleepLockCompleted,
          ),
          hasLength(1),
        );
        expect(provider.isWakeAlarmOpen, isTrue);

        // Pengguna mematikan alarm lewat tombol "Matikan Alarm": audio
        // berhenti, sesi tetap tersimpan sekali, dan layar alarm tertutup.
        final dismissed = await provider.dismissWakeAlarmAndSave(
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
        );
        await pumpEventQueue(times: 10);
        expect(dismissed.id, record.id);
        expect(provider.isWakeAlarmOpen, isFalse);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isFalse);
        expect(history.records, hasLength(1));

        // Trigger hadir lagi setelah alarm dimatikan: tidak memutar alarm lagi
        // dan tidak mencatat ganda.
        final afterDismiss = await provider.finalizePendingSleepOnUserPresent(
          settings: alarmSettings,
          activeSchedule: schedule,
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
          presentAt: DateTime(2026, 1, 1, 5, 20),
        );
        expect(afterDismiss!.durationLabel, '3j 38m');
        expect(provider.isWakeAlarmOpen, isFalse);
        expect(history.records, hasLength(1));
      },
    );

    test(
      'alarm tetap berbunyi sekali tanpa batas walau tiba jauh setelah jam bangun, lalu Matikan Alarm menyimpan sesi',
      () async {
        await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: alarmSettings,
          onRequestAdminPermission: () async => true,
          startAt: DateTime(2026, 1, 1, 1, 35),
        );

        final record = await provider.handleWakeTimeArrived(
          settings: alarmSettings,
          activeSchedule: schedule,
          reachedAt: DateTime(2026, 1, 2, 12, 0),
        );
        await pumpEventQueue(times: 20);

        expect(record, isNull);
        expect(provider.pendingSleep, isNotNull);
        expect(provider.isWakeAlarmOpen, isTrue);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isTrue);
        expect(history.records, isEmpty);

        final dismissed = await provider.dismissWakeAlarmAndSave(
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
        );
        await pumpEventQueue(times: 10);

        expect(dismissed.bedtime, '01:35');
        expect(provider.pendingSleep, isNull);
        expect(provider.isWakeAlarmOpen, isFalse);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isFalse);
        expect(history.records, hasLength(1));
        expect(report.hasData, isTrue);
        expect(cache.getPendingSleep(), isNull);
        expect(cache.getActiveSession(), isNull);
        expect(fakePlugin.zonedCalls, isEmpty);
      },
    );
  });
}
