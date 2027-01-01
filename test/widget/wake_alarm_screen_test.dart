import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const deviceChannel = MethodChannel('id.ac.unida.sleeply/device_admin');

  late LocalCacheService cache;
  late SleepSessionProvider sessionProvider;

  setUp(() async {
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
    final deviceAdmin = DeviceAdminService();
    final itunes = ItunesService(cache);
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

  testWidgets(
    'WakeAlarmScreen tampil layar penuh dengan label Alarm, jam, tanggal, dan tombol Matikan Alarm tanpa Tunda',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var dismissed = false;
      final firestore = FirestoreService(cache);
      final deviceAdmin = DeviceAdminService();
      final itunes = ItunesService(cache);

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
              value: HistoryProvider(firestore),
            ),
            ChangeNotifierProvider<ReportProvider>.value(
              value: ReportProvider(firestore),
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
      expect(find.text('Matikan Alarm'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^[A-Z][a-z]{2}, \d{1,2} [A-Z][a-z]{2}$')),
          findsOneWidget);
      // Tidak ada lagi tombol/teks tunda maupun batas pengulangan.
      expect(find.textContaining('Tunda'), findsNothing);
      expect(find.textContaining('Ulang'), findsNothing);
      expect(dismissed, isFalse);

      // Tombol Matikan Alarm dapat ditekan dan memicu kembali ke Dashboard.
      await tester.tap(find.text('Matikan Alarm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(dismissed, isTrue);
      expect(sessionProvider.isWakeAlarmOpen, isFalse);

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
