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
import 'package:sleeply/services/notification_service.dart';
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
      NotificationService(),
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
      'enterSleepLock mengunci kiosk, menjadwalkan alarm bangun dengan batas repeat, dan mencatat log per UID',
      () async {
        final entered = await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: const AppSettings(
            deviceAdmin: true,
            snoozeMinutes: 5,
            repeatCount: '3',
          ),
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
        // Batas: 05:10 + 3 * 5 menit = 05:25.
        expect(
          wakeArgs['wakeLimitMs'],
          DateTime(2026, 1, 1, 5, 25).millisecondsSinceEpoch,
        );

        expect(logs.logs, hasLength(1));
        expect(logs.logs.single.type, SleepNotificationType.sleepLockOn);
        expect(logs.logs.single.message, 'Sleep Lock aktif • mulai 01:35');
        expect(cache.getNotificationLogs('uid-test'), hasLength(1));
        expect(cache.getNotificationLogs('uid-lain'), isEmpty);
        expect(NotificationLogProvider(cache, initialUid: 'uid-lain').logs, isEmpty);
      },
    );

    test(
      'repeatCount forever mengirim batas alarm 0 (tanpa batas) ke native dan pending',
      () async {
        await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: const AppSettings(
            repeatCount: 'forever',
            wakeAlarmEnabled: true,
          ),
          onRequestAdminPermission: () async => true,
          startAt: DateTime(2026, 1, 1, 1, 35),
        );

        expect(wakeAlarmArgs()['wakeLimitMs'], 0);

        await provider.handleWakeTimeArrived(
          settings: const AppSettings(
            repeatCount: 'forever',
            wakeAlarmEnabled: true,
          ),
          activeSchedule: schedule,
          onAutoStoppedUnattended: () {},
          reachedAt: DateTime(2026, 1, 1, 5, 10),
        );

        expect(provider.pendingSleep, isNotNull);
        expect(provider.pendingSleep!.wakeLimitMs, isNull);
        expect(
          provider.pendingSleep!.isWithinWakeWindow(DateTime(2030, 1, 1)),
          isTrue,
        );
        expect(provider.isWakeAlarmOpen, isTrue);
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
        settings: const AppSettings(wakeAlarmEnabled: false),
        activeSchedule: schedule,
        onAutoStoppedUnattended: () {},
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
    const alarmSettings = AppSettings(
      deviceAdmin: true,
      wakeAlarmEnabled: true,
      snoozeMinutes: 5,
      repeatCount: '3',
    );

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
          onAutoStoppedUnattended: () {},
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
        expect(
          provider.pendingSleep!.wakeLimitMs,
          DateTime(2026, 1, 1, 5, 25).millisecondsSinceEpoch,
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
        expect(provider.isWakeSummaryOpen, isFalse);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isTrue);
        final player = fakePlatform.lastPlayer!;
        expect(player.loopMode, LoopModeMessage.one);
        expect(player.playCalls, 1);
        expect(player.volumeHistory, contains(1.0));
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
          onAutoStoppedUnattended: () {},
          reachedAt: DateTime(2026, 1, 1, 5, 10),
        );
        await pumpEventQueue(times: 30);

        final record = await provider.finalizePendingSleepOnUserPresent(
          settings: alarmSettings,
          activeSchedule: schedule,
          onAutoStoppedUnattended: () {},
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
        expect(provider.isWakeSummaryOpen, isFalse);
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
          onAutoStoppedUnattended: () {},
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

        // Pengguna mematikan alarm: audio berhenti dan ringkasan tampil.
        await provider.dismissWakeAlarm();
        await pumpEventQueue(times: 10);
        expect(provider.isWakeAlarmOpen, isFalse);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isFalse);

        // Trigger hadir lagi setelah alarm dimatikan: hanya ringkasan, tanpa alarm.
        final afterDismiss = await provider.finalizePendingSleepOnUserPresent(
          settings: alarmSettings,
          activeSchedule: schedule,
          onAutoStoppedUnattended: () {},
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
          presentAt: DateTime(2026, 1, 1, 5, 20),
        );
        expect(afterDismiss!.durationLabel, '3j 38m');
        expect(provider.isWakeAlarmOpen, isFalse);
        expect(provider.isWakeSummaryOpen, isTrue);
        expect(history.records, hasLength(1));

        provider.dismissWakeSummary();
        expect(provider.isWakeSummaryOpen, isFalse);
      },
    );

    test(
      'tiba di jam bangun setelah batas repeat terlewati: alarm tidak berbunyi dan tidur langsung dicatat',
      () async {
        await provider.enterSleepLock(
          activeSchedule: schedule,
          settings: alarmSettings,
          onRequestAdminPermission: () async => true,
          startAt: DateTime(2026, 1, 1, 1, 35),
        );

        // Batas alarm 05:25; tiba pukul 05:30.
        final record = await provider.handleWakeTimeArrived(
          settings: alarmSettings,
          activeSchedule: schedule,
          onAutoStoppedUnattended: () {},
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
          reachedAt: DateTime(2026, 1, 1, 5, 30),
        );
        await pumpEventQueue(times: 20);

        expect(record, isNotNull);
        expect(record!.bedtime, '01:35');
        expect(record.waketime, '05:30');
        expect(record.durationLabel, '3j 55m');
        expect(provider.pendingSleep, isNull);
        expect(provider.isWakeAlarmOpen, isFalse);
        expect(provider.isWakeSummaryOpen, isTrue);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isFalse);
        expect(
          fakePlatform.players.where((player) => player.playCalls > 0),
          isEmpty,
        );
        expect(history.records, hasLength(1));
        expect(report.hasData, isTrue);
        expect(cache.getPendingSleep(), isNull);
        expect(cache.getActiveSession(), isNull);
      },
    );

    test('repeat forever tetap membunyikan alarm walau tiba jauh setelah jam bangun',
        () async {
      const foreverSettings = AppSettings(
        deviceAdmin: true,
        wakeAlarmEnabled: true,
        repeatCount: 'forever',
      );
      await provider.enterSleepLock(
        activeSchedule: schedule,
        settings: foreverSettings,
        onRequestAdminPermission: () async => true,
        startAt: DateTime(2026, 1, 1, 1, 35),
      );

      final record = await provider.handleWakeTimeArrived(
        settings: foreverSettings,
        activeSchedule: schedule,
        onAutoStoppedUnattended: () {},
        reachedAt: DateTime(2026, 1, 2, 12, 0),
      );
      await pumpEventQueue(times: 20);

      expect(record, isNull);
      expect(provider.pendingSleep, isNotNull);
      expect(provider.isWakeAlarmOpen, isTrue);
      expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isTrue);
      expect(history.records, isEmpty);
    });
  });

  group('Snooze alarm bangun & batas repeat', () {
    const snoozeSettings = AppSettings(
      deviceAdmin: true,
      wakeAlarmEnabled: true,
      snoozeMinutes: 5,
      repeatCount: '3',
    );

    test(
      'snooze menjadwalkan alarm tunda dan replay masih dalam batas; melewati batas menghentikan alarm',
      () async {
        final now = DateTime.now();
        final startMs = now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch;
        final wakeTargetMs = now.subtract(const Duration(seconds: 5)).millisecondsSinceEpoch;
        final wakeLimitMs = now.add(const Duration(minutes: 5)).millisecondsSinceEpoch;

        await provider.handleWakeTimeArrived(
          settings: snoozeSettings,
          activeSchedule: schedule,
          onAutoStoppedUnattended: () {},
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
          reachedAt: now,
          nativeInfo: {
            'startTimeMs': startMs,
            'bedtime': DateFormatters.formatHHMM(
              DateTime.fromMillisecondsSinceEpoch(startMs),
            ),
            'waketime': '05:10',
            'wakeTargetMs': wakeTargetMs,
            'wakeLimitMs': wakeLimitMs,
            'scheduleId': 'sch-ujian',
          },
        );
        await pumpEventQueue(times: 20);
        expect(provider.pendingSleep, isNotNull);
        expect(provider.isWakeAlarmOpen, isTrue);

        await provider.snoozeWakeAlarm(onSnoozeExpired: () {});
        await pumpEventQueue(times: 10);

        expect(provider.isWakeAlarmOpen, isFalse);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isFalse);
        expect(fakePlugin.zonedCalls, hasLength(1));
        final snoozeCall = fakePlugin.zonedCalls.single;
        expect(snoozeCall.id, 1003);
        expect(snoozeCall.title, 'Alarm Tunda Sleeply');
        expect(
          snoozeCall.body,
          'Waktu tunda 5 menit selesai. Waktunya bangun!',
        );
        expect(snoozeCall.payload, 'sleeply.snooze');

        // Masih dalam batas wakeLimitMs: alarm berbunyi lagi.
        await provider.triggerSnoozedWakeAlarm(
          settings: snoozeSettings,
          activeSchedule: schedule,
          onAutoStoppedUnattended: () {},
        );
        await pumpEventQueue(times: 20);
        expect(provider.isWakeAlarmOpen, isTrue);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isTrue);
      },
    );

    test(
      'triggerSnoozedWakeAlarm setelah batas repeat berakhir tidak membunyikan alarm',
      () async {
        final now = DateTime.now();
        final startMs = now.subtract(const Duration(hours: 3)).millisecondsSinceEpoch;
        final wakeTargetMs = now.subtract(const Duration(minutes: 10)).millisecondsSinceEpoch;
        final wakeLimitMs = now.subtract(const Duration(minutes: 1)).millisecondsSinceEpoch;

        final record = await provider.handleWakeTimeArrived(
          settings: snoozeSettings,
          activeSchedule: schedule,
          onAutoStoppedUnattended: () {},
          uid: 'uid-test',
          historyProvider: history,
          reportProvider: report,
          reachedAt: now,
          nativeInfo: {
            'startTimeMs': startMs,
            'bedtime': '01:35',
            'waketime': '05:10',
            'wakeTargetMs': wakeTargetMs,
            'wakeLimitMs': wakeLimitMs,
            'scheduleId': 'sch-ujian',
          },
        );
        expect(record, isNotNull);
        expect(provider.isWakeAlarmOpen, isFalse);
        expect(provider.isWakeSummaryOpen, isTrue);
        expect(provider.lastWakeRecord, isNotNull);

        await provider.triggerSnoozedWakeAlarm(
          settings: snoozeSettings,
          activeSchedule: schedule,
          onAutoStoppedUnattended: () {},
        );
        await pumpEventQueue(times: 20);

        expect(provider.isWakeAlarmOpen, isFalse);
        expect(audioService.isPlaying('alarm-1', 'wake-alarm'), isFalse);
        expect(
          fakePlatform.players.where((player) => player.playCalls > 0),
          isEmpty,
        );
        expect(fakePlugin.zonedCalls, isEmpty);
      },
    );
  });
}
