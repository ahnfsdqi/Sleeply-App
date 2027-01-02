import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/app_settings.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/providers/auth_provider.dart';
import 'package:sleeply/providers/history_provider.dart';
import 'package:sleeply/providers/report_provider.dart';
import 'package:sleeply/providers/schedule_provider.dart';
import 'package:sleeply/providers/settings_provider.dart';
import 'package:sleeply/providers/sleep_session_provider.dart';
import 'package:sleeply/screens/wake_alarm_screen.dart';
import 'package:sleeply/services/audio_service.dart';
import 'package:sleeply/services/auth_service.dart';
import 'package:sleeply/services/device_admin_service.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';
import 'package:sleeply/services/notification_service.dart';
import 'package:sleeply/utils/date_formatters.dart';

import '../support/fake_just_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const deviceChannel = MethodChannel('id.ac.unida.sleeply/device_admin');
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
  late DeviceAdminService deviceAdmin;
  late SleepAudioService audio;
  late SleepSessionProvider sessionProvider;

  setUpAll(() async {
    JustAudioPlatform.instance = fakePlatform;
    tempDir = await Directory.systemTemp.createTemp('sleeply_wake_alarm_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getTemporaryDirectory') return tempDir.path;
      return null;
    });
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {
      // File sementara masih terkunci singkat di Windows; diabaikan.
    }
  });

  setUp(() async {
    fakePlatform.reset();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deviceChannel, (call) async {
      switch (call.method) {
        case 'isOverlayPermissionGranted':
        case 'isAdminActive':
        case 'requestAdminPermission':
          return true;
        default:
          return null;
      }
    });
    cache = await LocalCacheService.create();
    deviceAdmin = DeviceAdminService();
    final itunes = ItunesService(cache);
    audio = SleepAudioService(itunes);
    sessionProvider = SleepSessionProvider(
      cache,
      audio,
      deviceAdmin,
    );
  });

  tearDown(() async {
    sessionProvider.dispose();
    audio.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deviceChannel, null);
    await pumpEventQueue(times: 10);
  });

  testWidgets(
    'WakeAlarmScreen tampil layar penuh dengan label Alarm, jam, tanggal, dan geseran Slide to Unlock tanpa Tunda',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var dismissed = false;
      final firestore = FirestoreService(cache);
      final itunes = ItunesService(cache);
      final history = HistoryProvider(firestore);
      final report = ReportProvider(firestore);

      // Jam bangun tiba: sesi berpindah ke pending dan alarm bangun loop
      // langsung berbunyi sebelum WakeAlarmScreen ditampilkan.
      await tester.runAsync(() async {
        await sessionProvider.enterSleepLock(
          activeSchedule: schedule,
          settings: const AppSettings(),
          onRequestAdminPermission: () async => true,
          startAt: DateTime(2026, 1, 1, 1, 35),
        );
        await sessionProvider.handleWakeTimeArrived(
          settings: const AppSettings(),
          activeSchedule: schedule,
          reachedAt: DateTime(2026, 1, 1, 5, 10),
        );
      });
      await tester.pump();
      expect(sessionProvider.isWakeAlarmOpen, isTrue);
      expect(audio.isPlaying('alarm-1', 'wake-alarm'), isTrue);
      expect(fakePlatform.lastPlayer!.loopMode, LoopModeMessage.one);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<DeviceAdminService>.value(value: deviceAdmin),
            Provider<NotificationService>.value(value: NotificationService()),
            ChangeNotifierProvider<AuthProvider>.value(
              value: AuthProvider(AuthService(cache), cache),
            ),
            ChangeNotifierProvider<SettingsProvider>.value(
              value: SettingsProvider(cache, deviceAdmin),
            ),
            ChangeNotifierProvider<ScheduleProvider>.value(
              value: ScheduleProvider(
                firestore,
                itunes,
                NotificationService(),
                cache,
                deviceAdminService: deviceAdmin,
              ),
            ),
            ChangeNotifierProvider<HistoryProvider>.value(
              value: history,
            ),
            ChangeNotifierProvider<ReportProvider>.value(
              value: report,
            ),
            ChangeNotifierProvider<SleepSessionProvider>.value(
              value: sessionProvider,
            ),
          ],
          child: MaterialApp(
            home: WakeAlarmScreen(onDismissed: () => dismissed = true),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Alarm'), findsOneWidget);
      expect(find.text('Slide to Unlock'), findsOneWidget);
      expect(find.text('Matikan Alarm'), findsNothing);
      expect(find.textContaining(RegExp(r'^[A-Z][a-z]{2}, \d{1,2} [A-Z][a-z]{2}$')),
          findsOneWidget);
      // Tidak ada lagi tombol/teks tunda maupun batas pengulangan.
      expect(find.textContaining('Tunda'), findsNothing);
      expect(find.textContaining('Ulang'), findsNothing);
      expect(dismissed, isFalse);

      final track = find.byKey(const ValueKey('wake_alarm_slide_track'));
      final thumb = find.byKey(const ValueKey('wake_alarm_slide_thumb'));
      final trackWidth = tester.getSize(track).width;
      final initialThumbLeft = tester.getTopLeft(thumb).dx;

      double slideLabelOpacity() {
        return tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.text('Slide to Unlock'),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity;
      }

      expect(slideLabelOpacity(), 1.0);

      // Geser sebagian (< 85%): teks "Slide to Unlock" memudar mengikuti
      // tombol, alarm tetap berbunyi, lalu tombol & teks kembali ke posisi awal.
      final partialGesture = await tester.startGesture(tester.getCenter(thumb));
      await partialGesture.moveBy(Offset(trackWidth * 0.4, 0));
      await tester.pump();
      expect(slideLabelOpacity(), lessThan(1.0));
      expect(slideLabelOpacity(), greaterThan(0.0));
      await partialGesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(dismissed, isFalse);
      expect(sessionProvider.isWakeAlarmOpen, isTrue);
      expect(audio.isPlaying('alarm-1', 'wake-alarm'), isTrue);
      expect(slideLabelOpacity(), 1.0);
      expect(
        tester.getTopLeft(thumb).dx,
        moreOrLessEquals(initialThumbLeft, epsilon: 0.5),
      );

      // Geser melewati 85% lintasan: alarm berhenti, riwayat tidur tersimpan,
      // dan pengguna kembali ke Dashboard.
      await tester.drag(thumb, Offset(trackWidth, 0));
      await tester.pump();
      for (var i = 0; i < 40 && !dismissed; i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        });
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(dismissed, isTrue);
      expect(sessionProvider.isWakeAlarmOpen, isFalse);
      expect(audio.isPlaying('alarm-1', 'wake-alarm'), isFalse);
      expect(history.records, hasLength(1));

      // Lepas widget agar timer jam dibatalkan.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Format tanggal ringkas lokal menghasilkan contoh Jum, 1 Jan',
      (tester) async {
    expect(
      DateFormatters.formatShortIndonesianDate(DateTime(2027, 1, 1)),
      'Jum, 1 Jan',
    );
  });
}
