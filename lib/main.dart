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
  // Log notifikasi dimuat ulang per UID aktif setelah login/restore sesi
  // agar riwayat akun sebelumnya tidak terbaca oleh akun baru.
  final notificationLogProvider = NotificationLogProvider(
    localCache,
    initialUid: null,
  );
  // Prioritaskan trigger HP dibuka / alarm bangun native: bila aplikasi
  // dibuka karena jam bangun sudah tiba, jangan aktifkan lagi Sleep
  // Lock/kiosk. Sesi tidur pending dicatat saat pengguna membuka HP.
  final pendingSummaryTrigger =
      await deviceAdminService.consumeWakeSummaryTrigger();
  final pendingWakeTrigger = pendingSummaryTrigger == null
      ? await deviceAdminService.consumeWakeAlarmTrigger()
      : null;
  if (pendingSummaryTrigger != null) {
    deviceAdminService.stashWakeSummaryTrigger(pendingSummaryTrigger);
    await deviceAdminService.setSleepLockActive(false);
    await deviceAdminService.disableKioskLock();
  } else if (pendingWakeTrigger != null) {
    deviceAdminService.stashWakeAlarmTrigger(pendingWakeTrigger);
    await deviceAdminService.setSleepLockActive(false);
    await deviceAdminService.disableKioskLock();
  } else {
    final snapshot = await deviceAdminService.getPendingSleepSnapshot();
    final snapshotActive = snapshot?['active'] == true;
    final pendingStartMs = (snapshot?['startTimeMs'] as num?)?.toInt() ?? 0;
    final hasSavedActiveSession =
        localCache.getActiveSession()?.active ?? false;

    if (snapshotActive || (hasSavedActiveSession && pendingStartMs <= 0)) {
      await deviceAdminService.setSleepLockActive(true);
    } else if (hasSavedActiveSession && pendingStartMs > 0) {
      // Jam bangun sudah lewat secara native: biarkan Splash mencatat sesi
      // pending dan menampilkan ringkasan tanpa mengunci ulang layar.
      await deviceAdminService.setSleepLockActive(false);
      await deviceAdminService.disableKioskLock();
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
