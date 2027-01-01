import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/services/device_admin_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('id.ac.unida.sleeply/device_admin');
  late List<MethodCall> calls;
  late DeviceAdminService service;
  late Future<dynamic> Function(MethodCall call)? handler;

  const schedule = SleepSchedule(
    id: 'sch-1',
    label: 'Jadwal Malam',
    bedtime: '22:00',
    waketime: '05:00',
    days: ['Sen', 'Rab'],
    sleepMusicId: 'itn-1',
    wakeMusicId: 'alarm-1',
    active: true,
  );

  setUp(() {
    calls = [];
    handler = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final current = handler;
      if (current != null) return current(call);
      return null;
    });
    service = DeviceAdminService();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> simulateNativeCall(String method, dynamic arguments) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, arguments),
      ),
      (_) {},
    );
  }

  group('Sinkronisasi jadwal & alarm native', () {
    test('syncSleepSchedules mengirim jadwal, pengingat, notifikasi, dan uid',
        () async {
      await service.syncSleepSchedules(
        const [schedule],
        reminderMinutes: 20,
        notificationsEnabled: false,
        uid: 'uid-1',
      );

      expect(calls, hasLength(1));
      expect(calls.single.method, 'syncSleepSchedules');
      final args = Map<String, dynamic>.from(calls.single.arguments as Map);
      final schedules = (args['schedules'] as List).cast<Map>();
      expect(schedules, hasLength(1));
      final payload = Map<String, dynamic>.from(schedules.single);
      expect(payload['id'], 'sch-1');
      expect(payload['label'], 'Jadwal Malam');
      expect(payload['bedtime'], '22:00');
      expect(payload['waketime'], '05:00');
      expect(payload['days'], ['Sen', 'Rab']);
      expect(payload['sleepMusicId'], 'itn-1');
      expect(payload['wakeMusicId'], 'alarm-1');
      expect(payload['active'], true);
      expect(payload['updatedAtMs'], isA<int>());
      expect(args['reminderMinutes'], 20);
      expect(args['notificationsEnabled'], false);
      expect(args['uid'], 'uid-1');
    });

    test('scheduleWakeAlarm mengirim seluruh data sesi & batas alarm', () async {
      await service.scheduleWakeAlarm(
        triggerAtMs: 1767213000000,
        scheduleId: 'sch-1',
        scheduleTitle: 'Jadwal Malam',
        startTimeMs: 1767197700000,
        bedtime: '01:35',
        waketime: '05:10',
        wakeLimitMs: 1767213900000,
      );

      expect(calls.single.method, 'scheduleWakeAlarm');
      expect(calls.single.arguments, {
        'triggerAtMs': 1767213000000,
        'scheduleId': 'sch-1',
        'scheduleTitle': 'Jadwal Malam',
        'startTimeMs': 1767197700000,
        'bedtime': '01:35',
        'waketime': '05:10',
        'wakeLimitMs': 1767213900000,
      });
    });

    test('savePendingSleep mengirim batas alarm 0 saat tanpa batas', () async {
      await service.savePendingSleep(
        startTimeMs: 100,
        bedtime: '22:00',
        waketime: '05:00',
        wakeTargetMs: 200,
        wakeLimitMs: null,
        scheduleId: 'sch-1',
      );

      expect(calls.single.method, 'savePendingSleep');
      expect(calls.single.arguments, {
        'startTimeMs': 100,
        'bedtime': '22:00',
        'waketime': '05:00',
        'wakeTargetMs': 200,
        'wakeLimitMs': 0,
        'scheduleId': 'sch-1',
      });
    });

    test('kontrol Sleep Lock memanggil method native yang sesuai', () async {
      await service.setSleepLockActive(true);
      await service.enableKioskLock();
      await service.disableKioskLock();
      await service.cancelWakeAlarm();
      await service.clearPendingSleep();

      expect(
        calls.map((call) => call.method).toList(),
        [
          'setSleepLockActive',
          'enableKioskLock',
          'disableKioskLock',
          'cancelWakeAlarm',
          'clearPendingSleep',
        ],
      );
      expect(calls.first.arguments, {'active': true});
    });

    test('consume triggers mengembalikan null saat native mengembalikan map kosong',
        () async {
      handler = (_) async => <String, dynamic>{};

      expect(await service.consumeWakeAlarmTrigger(), isNull);
      expect(await service.consumeWakeSummaryTrigger(), isNull);
      expect(await service.consumeSleepLockTrigger(), isNull);
      expect(await service.getPendingSleepSnapshot(), isNull);
    });

    test('consume triggers menormalkan key map dari native', () async {
      handler = (call) async {
        if (call.method == 'consumeSleepLockTrigger') {
          return {'scheduleId': 'sch-1', 7: 'angka'};
        }
        if (call.method == 'consumeWakeAlarmTrigger') {
          return {'wakeTargetMs': 123, 'startTimeMs': 50};
        }
        if (call.method == 'consumeWakeSummaryTrigger') {
          return {'presentAtMs': 999, 'startTimeMs': 50};
        }
        if (call.method == 'getPendingSleepSnapshot') {
          return {'startTimeMs': 50, 'wakeTargetMs': 123};
        }
        return null;
      };

      expect(await service.consumeSleepLockTrigger(), {
        'scheduleId': 'sch-1',
        '7': 'angka',
      });
      expect(await service.consumeWakeAlarmTrigger(), {
        'wakeTargetMs': 123,
        'startTimeMs': 50,
      });
      expect(await service.consumeWakeSummaryTrigger(), {
        'presentAtMs': 999,
        'startTimeMs': 50,
      });
      expect(await service.getPendingSleepSnapshot(), {
        'startTimeMs': 50,
        'wakeTargetMs': 123,
      });
    });
  });

  group('Event & log pengingat dari native', () {
    test('log pengingat live disimpan sementara lalu digabung saat consume',
        () async {
      handler = (call) async {
        if (call.method == 'consumeBedtimeReminderLogs') {
          return [
            {'message': 'Log native tersimpan', 'reminderMinutes': 15},
          ];
        }
        return null;
      };

      // Handler belum terpasang (cold start): event live harus di-stash.
      await simulateNativeCall('bedtimeReminderLogged', {
        'message': 'Log live',
        'reminderMinutes': 10,
        'bedtime': '22:00',
      });

      final logs = await service.consumePendingBedtimeReminderLogs();
      expect(logs, [
        {'message': 'Log live', 'reminderMinutes': 10, 'bedtime': '22:00'},
        {'message': 'Log native tersimpan', 'reminderMinutes': 15},
      ]);

      // Stash sudah kosong dan native mengembalikan list lagi pada panggilan
      // berikutnya; ubah handler agar mengembalikan kosong untuk memastikan.
      handler = (call) async => [];
      expect(await service.consumePendingBedtimeReminderLogs(), isEmpty);
    });

    test('log pengingat live langsung diteruskan ke handler bila terpasang',
        () async {
      final received = <Map<String, dynamic>>[];
      service.setBedtimeReminderLogHandler((data) async {
        received.add(data);
      });

      await simulateNativeCall('bedtimeReminderLogged', {
        'message': 'Langsung',
        2: 'dua',
      });

      expect(received, [
        {'message': 'Langsung', '2': 'dua'},
      ]);

      handler = (call) async => [];
      expect(await service.consumePendingBedtimeReminderLogs(), isEmpty);
    });

    test('consumePendingBedtimeReminderLogs mengabaikan entri native kosong',
        () async {
      handler = (call) async {
        if (call.method == 'consumeBedtimeReminderLogs') {
          return [
            'bukan map',
            <String, dynamic>{},
            {'message': 'valid'},
          ];
        }
        return null;
      };

      final logs = await service.consumePendingBedtimeReminderLogs();
      expect(logs, [
        {'message': 'valid'},
      ]);
    });

    test('trigger alarm bangun & ringkasan di-stash bila handler belum siap',
        () async {
      await simulateNativeCall('wakeAlarmTriggered', {
        'wakeTargetMs': 123,
        'source': 'native_wake_alarm',
      });
      await simulateNativeCall('wakeSummaryTriggered', null);

      expect(await service.takeStashedWakeAlarmTrigger(), {
        'wakeTargetMs': 123,
        'source': 'native_wake_alarm',
      });
      expect(await service.takeStashedWakeAlarmTrigger(), isNull);

      expect(await service.takeStashedWakeSummaryTrigger(), {
        'source': 'native_user_present',
      });
      expect(await service.takeStashedWakeSummaryTrigger(), isNull);
    });

    test('trigger alarm bangun & ringkasan diteruskan ke handler bila siap',
        () async {
      final wakeEvents = <Map<String, dynamic>>[];
      final summaryEvents = <Map<String, dynamic>>[];
      service.setWakeAlarmTriggerHandler((data) async => wakeEvents.add(data));
      service.setWakeSummaryTriggerHandler(
        (data) async => summaryEvents.add(data),
      );

      await simulateNativeCall('wakeAlarmTriggered', {
        'wakeTargetMs': 456,
        'withinWakeWindow': true,
      });
      await simulateNativeCall('wakeSummaryTriggered', {
        'startTimeMs': 100,
        'presentAtMs': 400,
      });

      expect(wakeEvents, [
        {'wakeTargetMs': 456, 'withinWakeWindow': true},
      ]);
      expect(summaryEvents, [
        {'startTimeMs': 100, 'presentAtMs': 400},
      ]);
      expect(await service.takeStashedWakeAlarmTrigger(), isNull);
      expect(await service.takeStashedWakeSummaryTrigger(), isNull);
    });

    test('trigger Sleep Lock diteruskan ke handler dengan data default',
        () async {
      final events = <Map<String, dynamic>>[];
      service.setSleepLockTriggerHandler((data) async => events.add(data));

      await simulateNativeCall('sleepLockTriggered', null);
      await simulateNativeCall('sleepLockTriggered', {'scheduleId': 'sch-1'});

      expect(events, [
        {'source': 'native_alarm'},
        {'scheduleId': 'sch-1'},
      ]);
    });

    test('stashSleepLockTrigger dapat diambil sekali', () async {
      service.stashSleepLockTrigger({'scheduleId': 'sch-9'});
      expect(await service.takeStashedSleepLockTrigger(), {'scheduleId': 'sch-9'});
      expect(await service.takeStashedSleepLockTrigger(), isNull);
    });
  });

  group('Fallback saat channel error', () {
    test('PlatformException tidak melempar dan memakai nilai fallback', () async {
      handler = (_) async => throw PlatformException(code: 'ERR');

      expect(await service.isAdminActive(), isTrue);
      expect(await service.isAdminActive(fallbackState: false), isFalse);
      expect(await service.requestAdminPermission(), isFalse);
      expect(await service.removeAdminPermission(), isFalse);
      expect(await service.enableKioskLock(), isFalse);
      expect(await service.disableKioskLock(), isTrue);
      expect(await service.isDeviceLocked(), isFalse);
      expect(await service.canDrawOverlays(), isTrue);
      expect(await service.canDrawOverlays(fallbackState: false), isFalse);
      expect(await service.isOverlayPermissionGranted(), isTrue);
      expect(await service.requestOverlayPermission(), isFalse);
      expect(await service.consumeWakeAlarmTrigger(), isNull);
      expect(await service.consumeWakeSummaryTrigger(), isNull);
      expect(await service.consumeSleepLockTrigger(), isNull);
      expect(await service.getPendingSleepSnapshot(), isNull);
      expect(await service.consumePendingBedtimeReminderLogs(), isEmpty);

      // Method void tidak boleh melempar exception.
      await service.syncSleepSchedules(const [schedule]);
      await service.scheduleWakeAlarm(triggerAtMs: 100);
      await service.savePendingSleep(
        startTimeMs: 1,
        bedtime: '22:00',
        waketime: '05:00',
        wakeTargetMs: 2,
      );
      await service.setSleepLockActive(true);
      await service.cancelWakeAlarm();
      await service.clearPendingSleep();
      await service.clearPendingWakeAlarmTrigger();
      await service.clearPendingWakeSummaryTrigger();
      await service.clearPendingSleepLockTrigger();
    });
  });
}
