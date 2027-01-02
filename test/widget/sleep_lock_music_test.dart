import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/providers/schedule_provider.dart';
import 'package:sleeply/providers/settings_provider.dart';
import 'package:sleeply/providers/sleep_session_provider.dart';
import 'package:sleeply/screens/sleep_lock_screen.dart';
import 'package:sleeply/services/audio_service.dart';
import 'package:sleeply/services/device_admin_service.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';
import 'package:sleeply/services/notification_service.dart';

import '../support/fake_just_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  final fakePlatform = FakeJustAudioPlatform();
  late Directory tempDir;

  setUpAll(() async {
    JustAudioPlatform.instance = fakePlatform;
    tempDir = await Directory.systemTemp.createTemp('sleeply_lock_music_test_');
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

  testWidgets(
    'Kartu musik SleepLockScreen tampil saat diputar (LoopMode.off) dan tersembunyi setelah 1x putar selesai',
    (tester) async {
      fakePlatform.reset();
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cache = await LocalCacheService.create();
      final firestore = FirestoreService(cache);
      final deviceAdmin = DeviceAdminService();
      final itunes = ItunesService(cache);
      final audio = SleepAudioService(itunes);
      final settingsProvider = SettingsProvider(cache, deviceAdmin);
      final scheduleProvider = ScheduleProvider(
        firestore,
        itunes,
        NotificationService(),
        cache,
        deviceAdminService: deviceAdmin,
      );
      final sessionProvider = SleepSessionProvider(
        cache,
        audio,
        deviceAdmin,
      );

      addTearDown(() async {
        sessionProvider.dispose();
        audio.dispose();
        await pumpEventQueue(times: 10);
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(
              value: settingsProvider,
            ),
            ChangeNotifierProvider<ScheduleProvider>.value(
              value: scheduleProvider,
            ),
            ChangeNotifierProvider<SleepSessionProvider>.value(
              value: sessionProvider,
            ),
            ChangeNotifierProvider<SleepAudioService>.value(value: audio),
          ],
          child: MaterialApp(
            home: SleepLockScreen(
              onWakeTimeArrived: () {},
              onExitToDashboard: () {},
              onResumeAfterSnooze: () {},
            ),
          ),
        ),
      );

      // Tunggu pemuatan WAV offline + pemutaran benar-benar dimulai.
      for (var i = 0;
          i < 30 && !audio.isPlaying('itn-1', 'sleep-lock');
          i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump();
      }

      expect(tester.takeException(), isNull);
      final player = fakePlatform.lastPlayer;
      expect(player, isNotNull);
      expect(find.text('Sekali Putar'), findsNothing);
      expect(find.text('Selesai diputar (1x putar)'), findsNothing);
      expect(find.text('Berulang Otomatis (Loop)'), findsNothing);
      expect(find.text('SLEEPLY LOCK'), findsNothing);
      expect(player!.loopMode, LoopModeMessage.off);
      await tester.pump();
      // Selama musik berjalan, kartu musik tampil.
      expect(find.text('MUSIK TIDUR BERJALAN'), findsOneWidget);

      // Lagu selesai 1x putar: kartu musik disembunyikan otomatis.
      player.emitCompleted();
      for (var i = 0;
          i < 30 && !audio.isCompleted('itn-1', 'sleep-lock');
          i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
      }
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 100));

      expect(audio.isPlaying('itn-1', 'sleep-lock'), isFalse);
      expect(audio.isCompleted('itn-1', 'sleep-lock'), isTrue);
      expect(find.text('Selesai diputar (1x putar)'), findsNothing);
      expect(find.text('MUSIK TIDUR SELESAI'), findsNothing);
      expect(find.text('MUSIK TIDUR BERJALAN'), findsNothing);
      expect(find.text('Sekali Putar'), findsNothing);

      // Lepas widget agar fade timer/audio ikut dibersihkan.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
