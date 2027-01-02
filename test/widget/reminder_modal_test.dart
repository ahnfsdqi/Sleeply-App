import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/providers/auth_provider.dart';
import 'package:sleeply/providers/history_provider.dart';
import 'package:sleeply/providers/notification_log_provider.dart';
import 'package:sleeply/providers/report_provider.dart';
import 'package:sleeply/providers/schedule_provider.dart';
import 'package:sleeply/providers/settings_provider.dart';
import 'package:sleeply/providers/sleep_session_provider.dart';
import 'package:sleeply/screens/settings_screen.dart';
import 'package:sleeply/services/audio_service.dart';
import 'package:sleeply/services/auth_service.dart';
import 'package:sleeply/services/device_admin_service.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';
import 'package:sleeply/services/notification_service.dart';
import 'package:sleeply/widgets/wheel_duration_picker.dart';

import '../support/fake_local_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const deviceChannel = MethodChannel('id.ac.unida.sleeply/device_admin');

  late LocalCacheService cache;
  late SettingsProvider settingsProvider;
  late ScheduleProvider scheduleProvider;
  late SleepSessionProvider sessionProvider;
  late FakeLocalNotificationsPlugin fakePlugin;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    fakePlugin = FakeLocalNotificationsPlugin();
    FlutterLocalNotificationsPlatform.instance = fakePlugin;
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
    final deviceAdmin = DeviceAdminService();
    final firestore = FirestoreService(cache);
    final itunes = ItunesService(cache);
    settingsProvider = SettingsProvider(cache, deviceAdmin);
    scheduleProvider = ScheduleProvider(
      firestore,
      itunes,
      NotificationService(),
      cache,
      deviceAdminService: deviceAdmin,
    );
    sessionProvider = SleepSessionProvider(
      cache,
      SleepAudioService(itunes),
      deviceAdmin,
    );
  });

  tearDown(() async {
    sessionProvider.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deviceChannel, null);
    await pumpEventQueue(times: 10);
  });

  Widget buildSettingsApp() {
    final firestore = FirestoreService(cache);
    return MultiProvider(
      providers: [
        Provider<NotificationService>.value(value: NotificationService()),
        Provider<DeviceAdminService>.value(value: DeviceAdminService()),
        ChangeNotifierProvider<AuthProvider>.value(
          value: AuthProvider(AuthService(cache), cache),
        ),
        ChangeNotifierProvider<SettingsProvider>.value(
          value: settingsProvider,
        ),
        ChangeNotifierProvider<ScheduleProvider>.value(
          value: scheduleProvider,
        ),
        ChangeNotifierProvider<HistoryProvider>.value(
          value: HistoryProvider(firestore),
        ),
        ChangeNotifierProvider<ReportProvider>.value(
          value: ReportProvider(firestore),
        ),
        ChangeNotifierProvider<NotificationLogProvider>.value(
          value: NotificationLogProvider(cache),
        ),
        ChangeNotifierProvider<SleepSessionProvider>.value(
          value: sessionProvider,
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SettingsScreen(
            onReplayOnboarding: () {},
            onLoggedOut: () {},
          ),
        ),
      ),
    );
  }

  testWidgets(
    'Kartu Notifikasi Pengingat menampilkan pil menit dan membuka bottom sheet neo-brutalism dengan wheel 1-60',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await settingsProvider.updateReminderMinutes(10);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Target Durasi Tidur'), findsNothing);
      expect(find.text('Izin Sleep Lock Device Admin'), findsOneWidget);
      expect(find.text('Izin Sleep Lock (Overlay & Device Admin)'), findsNothing);
      expect(find.text('Notifikasi Pengingat'), findsOneWidget);
      expect(find.text('10 Mnt'), findsOneWidget);

      // Gulir bila kartu berada di bawah viewport lalu buka bottom sheet.
      await tester.ensureVisible(find.text('Notifikasi Pengingat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Notifikasi Pengingat'));
      await tester.pumpAndSettle();

      expect(find.text('Simpan Pengingat'), findsOneWidget);
      expect(find.text('Batal'), findsOneWidget);
      expect(find.text('Menit'), findsOneWidget);
      expect(find.byType(WheelMinutesPicker), findsOneWidget);
      expect(find.bySemanticsLabel('Tutup'), findsOneWidget);

      // Batal menutup bottom sheet tanpa mengubah pengaturan.
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Simpan Pengingat'), findsNothing);
      expect(settingsProvider.settings.reminderMinutes, 10);
    },
  );

  testWidgets(
    'Memutar wheel dan menekan Simpan Pengingat memperbarui reminderMinutes serta cache',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await settingsProvider.updateReminderMinutes(10);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Notifikasi Pengingat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Notifikasi Pengingat'));
      await tester.pumpAndSettle();

      // Geser wheel dua item (2 menit) ke nilai lebih besar.
      await tester.drag(
        find.byType(ListWheelScrollView),
        const Offset(0, -130),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan Pengingat'));
      await tester.pumpAndSettle();

      expect(find.text('Simpan Pengingat'), findsNothing);
      final saved = settingsProvider.settings.reminderMinutes;
      expect(saved, greaterThan(10));
      expect(saved, lessThanOrEqualTo(60));
      expect(cache.getSettings().reminderMinutes, saved);
      expect(find.text('$saved Mnt'), findsOneWidget);
      expect(fakePlugin.requestNotificationsPermissionCalls, greaterThan(0));
    },
  );

  testWidgets(
    'Kartu Tema Tampilan tidak lagi tersedia di layar Pengaturan',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      expect(find.text('Tema Tampilan'), findsNothing);
      expect(find.textContaining('Mode Terang'), findsNothing);
      expect(find.textContaining('Mode Gelap'), findsNothing);
      expect(find.text('Notifikasi Pengingat'), findsOneWidget);
    },
  );
}
