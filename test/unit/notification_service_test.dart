import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleeply/models/app_settings.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/services/notification_service.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../support/fake_local_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late tz.Location jakarta;
  late FakeLocalNotificationsPlugin fakePlugin;
  late NotificationService service;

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

  setUpAll(() {
    tz_data.initializeTimeZones();
    jakarta = tz.getLocation('Asia/Jakarta');
    tz.setLocalLocation(jakarta);
  });

  setUp(() {
    fakePlugin = FakeLocalNotificationsPlugin();
    FlutterLocalNotificationsPlatform.instance = fakePlugin;
    service = NotificationService();
  });

  group('Label hari & target pengingat / alarm bangun', () {
    test('weekdayFromLabel memetakan alias hari Indonesia', () {
      expect(NotificationService.weekdayFromLabel('Sen'), DateTime.monday);
      expect(NotificationService.weekdayFromLabel('Senin'), DateTime.monday);
      expect(NotificationService.weekdayFromLabel(' sel '), DateTime.tuesday);
      expect(NotificationService.weekdayFromLabel('Selasa'), DateTime.tuesday);
      expect(NotificationService.weekdayFromLabel('Rab'), DateTime.wednesday);
      expect(NotificationService.weekdayFromLabel('Rabu'), DateTime.wednesday);
      expect(NotificationService.weekdayFromLabel('Kam'), DateTime.thursday);
      expect(NotificationService.weekdayFromLabel('Kamis'), DateTime.thursday);
      expect(NotificationService.weekdayFromLabel('Jum'), DateTime.friday);
      expect(NotificationService.weekdayFromLabel('Jumat'), DateTime.friday);
      expect(NotificationService.weekdayFromLabel("Jum'at"), DateTime.friday);
      expect(NotificationService.weekdayFromLabel('Sab'), DateTime.saturday);
      expect(NotificationService.weekdayFromLabel('Sabtu'), DateTime.saturday);
      expect(NotificationService.weekdayFromLabel('Min'), DateTime.sunday);
      expect(NotificationService.weekdayFromLabel('Minggu'), DateTime.sunday);
      expect(NotificationService.weekdayFromLabel('Lainnya'), isNull);
    });

    test(
      'pengingat = bedtime - X menit, alarm bangun = hari berikutnya jam bangun',
      () {
        // Senin, 5 Januari 2026 pukul 12:00 WIB.
        final now = tz.TZDateTime(jakarta, 2026, 1, 5, 12, 0);
        expect(now.weekday, DateTime.monday);

        final targets = NotificationService.resolveScheduleTargets(
          bedtimeWeekday: DateTime.monday,
          bedMinutes: 22 * 60,
          wakeMinutes: 5 * 60,
          reminderMinutes: 15,
          now: now,
        );

        expect(targets.reminderTarget, tz.TZDateTime(jakarta, 2026, 1, 5, 21, 45));
        expect(targets.wakeTarget, tz.TZDateTime(jakarta, 2026, 1, 6, 5, 0));
      },
    );

    test(
      'pengingat hari ini sudah lewat: pengingat minggu depan, alarm bangun tetap dini hari besok',
      () {
        // Senin 21:50: pengingat 21:45 sudah lewat, tetapi jam bangun Selasa
        // 05:00 masih di depan sehingga tidak boleh ikut mundur 7 hari.
        final now = tz.TZDateTime(jakarta, 2026, 1, 5, 21, 50);

        final targets = NotificationService.resolveScheduleTargets(
          bedtimeWeekday: DateTime.monday,
          bedMinutes: 22 * 60,
          wakeMinutes: 5 * 60,
          reminderMinutes: 15,
          now: now,
        );

        expect(targets.reminderTarget, tz.TZDateTime(jakarta, 2026, 1, 12, 21, 45));
        expect(targets.wakeTarget, tz.TZDateTime(jakarta, 2026, 1, 6, 5, 0));
      },
    );

    test('tepat pada menit pengingat dijadwalkan minggu berikutnya', () {
      final now = tz.TZDateTime(jakarta, 2026, 1, 5, 21, 45);

      final targets = NotificationService.resolveScheduleTargets(
        bedtimeWeekday: DateTime.monday,
        bedMinutes: 22 * 60,
        wakeMinutes: 5 * 60,
        reminderMinutes: 15,
        now: now,
      );

      expect(targets.reminderTarget, tz.TZDateTime(jakarta, 2026, 1, 12, 21, 45));
      expect(targets.wakeTarget, tz.TZDateTime(jakarta, 2026, 1, 6, 5, 0));
    });

    test('jadwal tidak melewati tengah malam: alarm bangun di hari yang sama', () {
      // Senin 10:00, tidur 13:00, bangun 14:00.
      final now = tz.TZDateTime(jakarta, 2026, 1, 5, 10, 0);

      final targets = NotificationService.resolveScheduleTargets(
        bedtimeWeekday: DateTime.monday,
        bedMinutes: 13 * 60,
        wakeMinutes: 14 * 60,
        reminderMinutes: 15,
        now: now,
      );

      expect(targets.reminderTarget, tz.TZDateTime(jakarta, 2026, 1, 5, 12, 45));
      expect(targets.wakeTarget, tz.TZDateTime(jakarta, 2026, 1, 5, 14, 0));
    });

    test('pengingat lewat tetapi alarm bangun siang masih hari ini', () {
      // Senin 12:50: pengingat 12:45 sudah lewat, alarm 14:00 hari ini belum.
      final now = tz.TZDateTime(jakarta, 2026, 1, 5, 12, 50);

      final targets = NotificationService.resolveScheduleTargets(
        bedtimeWeekday: DateTime.monday,
        bedMinutes: 13 * 60,
        wakeMinutes: 14 * 60,
        reminderMinutes: 15,
        now: now,
      );

      expect(targets.reminderTarget, tz.TZDateTime(jakarta, 2026, 1, 12, 12, 45));
      expect(targets.wakeTarget, tz.TZDateTime(jakarta, 2026, 1, 5, 14, 0));
    });

    test('nextWeekdayAt mengembalikan kemunculan tepat setelah now', () {
      final now = tz.TZDateTime(jakarta, 2026, 1, 5, 12, 0);

      final todayLater = NotificationService.nextWeekdayAt(
        weekday: DateTime.monday,
        minuteOfDay: 13 * 60,
        now: now,
      );
      expect(todayLater, tz.TZDateTime(jakarta, 2026, 1, 5, 13, 0));

      final todayPassed = NotificationService.nextWeekdayAt(
        weekday: DateTime.monday,
        minuteOfDay: 11 * 60,
        now: now,
      );
      expect(todayPassed, tz.TZDateTime(jakarta, 2026, 1, 12, 11, 0));
    });
  });

  group('syncSchedulesNotifications (Android)', () {
    test(
      'hanya alarm bangun yang dijadwalkan plugin; pengingat ditangani native (tanpa ganda)',
      () async {
        const settings = AppSettings(
          notifications: true,
          reminderMinutes: 15,
          wakeAlarmEnabled: true,
          snoozeMinutes: 7,
        );

        final ok = await service.syncSchedulesNotifications(
          schedules: const [schedule],
          settings: settings,
        );

        expect(ok, isTrue);
        expect(fakePlugin.initialized, isTrue);
        expect(fakePlugin.zonedCalls, hasLength(2));

        final senCall = fakePlugin.zonedCalls.firstWhere(
          (call) => call.payload == 'sleeply.schedule.wake:sch-1:Sen',
        );
        final rabCall = fakePlugin.zonedCalls.firstWhere(
          (call) => call.payload == 'sleeply.schedule.wake:sch-1:Rab',
        );

        for (final call in [senCall, rabCall]) {
          expect(call.title, 'Alarm Bangun Sleeply: Jadwal Malam');
          expect(
            call.body,
            'Waktunya bangun! Alarm dijadwalkan pukul 05:00. '
            'Tunda 7 menit.',
          );
          expect(call.channelId, 'sleeply_wake_alarm');
          expect(call.importance, Importance.max);
          expect(call.priority, Priority.high);
          expect(call.category, AndroidNotificationCategory.alarm);
          expect(call.playSound, isTrue);
          expect(call.enableVibration, isTrue);
          expect(call.matchDateTimeComponents, DateTimeComponents.dayOfWeekAndTime);
          expect(call.scheduleMode, AndroidScheduleMode.exactAllowWhileIdle);
          expect(call.scheduledDate.isAfter(tz.TZDateTime.now(jakarta)), isTrue);
          expect(call.scheduledDate.hour, 5);
          expect(call.scheduledDate.minute, 0);
          expect(call.scheduledDate.second, 0);
        }

        // Senin tidur -> alarm bangun Selasa; Rabu tidur -> alarm bangun Kamis.
        expect(senCall.scheduledDate.weekday, DateTime.tuesday);
        expect(rabCall.scheduledDate.weekday, DateTime.thursday);
        expect(senCall.id, isNot(rabCall.id));
        expect(senCall.id, greaterThanOrEqualTo(20000));

        // Tidak ada notifikasi pengingat tidur dari Flutter di Android.
        expect(
          fakePlugin.zonedCalls.where(
            (call) => call.payload?.startsWith('sleeply.schedule.bedtime:') ?? false,
          ),
          isEmpty,
        );
      },
    );

    test('ID notifikasi stabil antar sinkronisasi dan hanya membatalkan milik Sleeply',
        () async {
      const settings = AppSettings(notifications: true, wakeAlarmEnabled: true);

      await service.syncSchedulesNotifications(
        schedules: const [schedule],
        settings: settings,
      );
      final firstIds = fakePlugin.zonedCalls.map((call) => call.id).toList()..sort();
      expect(firstIds, hasLength(2));

      // Simulasikan notifikasi terjadwal sebelumnya + notifikasi tunda yang
      // tidak boleh ikut dibatalkan.
      fakePlugin.pending.addAll([
        PendingNotificationRequest(
          firstIds.first,
          'lama',
          'lama',
          'sleeply.schedule.wake:sch-1:Sen',
        ),
        const PendingNotificationRequest(
          1003,
          'Alarm Tunda Sleeply',
          'Waktu tunda',
          'sleeply.snooze',
        ),
      ]);
      fakePlugin.cancelledIds.clear();
      fakePlugin.zonedCalls.clear();

      await service.syncSchedulesNotifications(
        schedules: const [schedule],
        settings: settings,
      );

      final secondIds = fakePlugin.zonedCalls.map((call) => call.id).toList()..sort();
      expect(secondIds, firstIds);
      expect(fakePlugin.cancelledIds, containsAll([1001, 1002, firstIds.first]));
      expect(fakePlugin.cancelledIds, isNot(contains(1003)));
      expect(fakePlugin.cancelledIds, isNot(contains(firstIds.last)));
    });

    test('notifikasi nonaktif: tidak menjadwalkan apa pun dan membersihkan jadwal lama',
        () async {
      fakePlugin.pending.add(
        const PendingNotificationRequest(
          20005,
          'lama',
          'lama',
          'sleeply.schedule.wake:sch-1:Sen',
        ),
      );

      final ok = await service.syncSchedulesNotifications(
        schedules: const [schedule],
        settings: const AppSettings(notifications: false),
      );

      expect(ok, isTrue);
      expect(fakePlugin.zonedCalls, isEmpty);
      expect(fakePlugin.cancelledIds, containsAll([1001, 1002, 20005]));
    });

    test('alarm bangun nonaktif di Android: pengingat tetap native, plugin tidak menjadwalkan',
        () async {
      final ok = await service.syncSchedulesNotifications(
        schedules: const [schedule],
        settings: const AppSettings(notifications: true, wakeAlarmEnabled: false),
      );

      expect(ok, isTrue);
      expect(fakePlugin.zonedCalls, isEmpty);
    });

    test('izin notifikasi belum aktif: sinkronisasi gagal dan tidak menjadwalkan',
        () async {
      fakePlugin.notificationsEnabled = false;

      final ok = await service.syncSchedulesNotifications(
        schedules: const [schedule],
        settings: const AppSettings(notifications: true),
      );

      expect(ok, isFalse);
      expect(fakePlugin.requestNotificationsPermissionCalls, 1);
      expect(fakePlugin.zonedCalls, isEmpty);
    });

    test('izin alarm presisi belum aktif memakai mode inexact', () async {
      fakePlugin.exactAlarmsAllowed = false;

      final ok = await service.syncSchedulesNotifications(
        schedules: const [schedule],
        settings: const AppSettings(notifications: true, wakeAlarmEnabled: true),
      );

      expect(ok, isTrue);
      expect(fakePlugin.zonedCalls, isNotEmpty);
      for (final call in fakePlugin.zonedCalls) {
        expect(call.scheduleMode, AndroidScheduleMode.inexactAllowWhileIdle);
      }
    });

    test('jadwal nonaktif, jam tidak valid, dan hari tidak dikenal dilewati',
        () async {
      final invalidTime = schedule.copyWith(id: 'sch-2', bedtime: '25:99');
      final inactive = schedule.copyWith(id: 'sch-3', active: false);
      final unknownDay = schedule.copyWith(id: 'sch-4', days: const ['HariAneh']);

      final ok = await service.syncSchedulesNotifications(
        schedules: [invalidTime, inactive, unknownDay],
        settings: const AppSettings(notifications: true, wakeAlarmEnabled: true),
      );

      expect(ok, isTrue);
      expect(fakePlugin.zonedCalls, isEmpty);
    });
  });

  group('Alarm tunda (snooze)', () {
    test('menjadwalkan notifikasi alarm tunda sesuai menit yang diminta', () async {
      final before = tz.TZDateTime.now(jakarta);
      await service.scheduleSnoozeAlarm(7);
      final after = tz.TZDateTime.now(jakarta);

      expect(fakePlugin.zonedCalls, hasLength(1));
      final call = fakePlugin.zonedCalls.single;
      expect(call.id, 1003);
      expect(call.title, 'Alarm Tunda Sleeply');
      expect(
        call.body,
        'Waktu tunda 7 menit selesai. Waktunya bangun!',
      );
      expect(call.payload, 'sleeply.snooze');
      expect(call.channelId, 'sleeply_wake_alarm');
      expect(call.category, AndroidNotificationCategory.alarm);
      expect(call.matchDateTimeComponents, isNull);
      expect(call.scheduleMode, AndroidScheduleMode.exactAllowWhileIdle);

      final earliest = before.add(const Duration(minutes: 7));
      final latest = after.add(const Duration(minutes: 7));
      expect(call.scheduledDate.millisecondsSinceEpoch,
          greaterThanOrEqualTo(earliest.millisecondsSinceEpoch));
      expect(call.scheduledDate.millisecondsSinceEpoch,
          lessThanOrEqualTo(latest.millisecondsSinceEpoch));
    });

    test('tidak menjadwalkan alarm tunda bila izin notifikasi mati', () async {
      fakePlugin.notificationsEnabled = false;
      await service.initialize();
      fakePlugin.zonedCalls.clear();

      await service.scheduleSnoozeAlarm(5);

      expect(fakePlugin.zonedCalls, isEmpty);
    });
  });
}
