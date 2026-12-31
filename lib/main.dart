import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'providers/auth_provider.dart';
import 'providers/history_provider.dart';
import 'providers/notification_log_provider.dart';
import 'providers/report_provider.dart';
import 'providers/schedule_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/sleep_session_provider.dart';
import 'services/audio_service.dart';
import 'services/auth_service.dart';
import 'services/device_admin_service.dart';
import 'services/firebase_bootstrap.dart';
import 'services/firestore_service.dart';
import 'services/itunes_service.dart';
import 'services/local_cache_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");
  await FirebaseBootstrap.initialize();
  final localCache = await LocalCacheService.create();
  final notificationService = NotificationService();
  await notificationService.initialize();

  final authService = AuthService(localCache);
  final firestoreService = FirestoreService(localCache);
  final itunesService = ItunesService(localCache);
  final audioService = SleepAudioService(itunesService);
  final deviceAdminService = DeviceAdminService();
  final notificationLogProvider = NotificationLogProvider(localCache);
  // Prioritaskan trigger alarm bangun native: bila aplikasi dibuka dari
  // alarm bangun, jangan aktifkan lagi Sleep Lock/kiosk, melainkan catat sesi
  // yang tersimpan lalu tampilkan Dashboard + banner Selamat Pagi.
  final pendingWakeTrigger = await deviceAdminService.consumeWakeAlarmTrigger();
  if (pendingWakeTrigger != null) {
    deviceAdminService.stashWakeAlarmTrigger(pendingWakeTrigger);
    await deviceAdminService.setSleepLockActive(false);
    await deviceAdminService.disableKioskLock();
  } else {
    final hasSavedActiveSession =
        localCache.getActiveSession()?.active ?? false;
    if (hasSavedActiveSession) {
      await deviceAdminService.setSleepLockActive(true);
    } else {
      // Jangan hapus status native bila aplikasi dibuka oleh alarm tidur:
      // receiver sudah menandai sleep_lock_active dan memulai penjaga layar.
      final pendingTrigger = await deviceAdminService.consumeSleepLockTrigger();
      if (pendingTrigger != null) {
        deviceAdminService.stashSleepLockTrigger(pendingTrigger);
      } else {
        await deviceAdminService.setSleepLockActive(false);
      }
    }
  }

  runApp(
    MultiProvider(
      providers: [
        Provider<LocalCacheService>.value(value: localCache),
        Provider<NotificationService>.value(value: notificationService),
        Provider<DeviceAdminService>.value(value: deviceAdminService),
        ChangeNotifierProvider<SleepAudioService>.value(value: audioService),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(authService, localCache),
        ),
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(localCache, deviceAdminService),
        ),
        ChangeNotifierProvider<ScheduleProvider>(
          create: (_) => ScheduleProvider(
            firestoreService,
            itunesService,
            notificationService,
            localCache,
            deviceAdminService: deviceAdminService,
          ),
        ),
        ChangeNotifierProvider<HistoryProvider>(
          create: (_) => HistoryProvider(firestoreService),
        ),
        ChangeNotifierProvider<ReportProvider>(
          create: (_) => ReportProvider(firestoreService),
        ),
        ChangeNotifierProvider<NotificationLogProvider>.value(
          value: notificationLogProvider,
        ),
        ChangeNotifierProvider<SleepSessionProvider>(
          create: (_) => SleepSessionProvider(
            localCache,
            audioService,
            deviceAdminService,
            notificationService,
            notificationLogs: notificationLogProvider,
          ),
        ),
      ],
      child: const SleeplyApp(),
    ),
  );
}
