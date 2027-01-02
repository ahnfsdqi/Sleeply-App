import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/providers/auth_provider.dart';
import 'package:sleeply/providers/schedule_provider.dart';
import 'package:sleeply/providers/settings_provider.dart';
import 'package:sleeply/screens/schedule_form_screen.dart';
import 'package:sleeply/services/auth_service.dart';
import 'package:sleeply/services/device_admin_service.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';
import 'package:sleeply/services/notification_service.dart';

import '../support/fake_local_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalCacheService cache;
  late SettingsProvider settingsProvider;
  late ScheduleProvider scheduleProvider;
  late AuthProvider authProvider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterLocalNotificationsPlatform.instance =
        FakeLocalNotificationsPlugin();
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
    authProvider = AuthProvider(AuthService(cache), cache);
  });

  Widget buildForm({SleepSchedule? editingSchedule}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
        ChangeNotifierProvider<ScheduleProvider>.value(value: scheduleProvider),
      ],
      child: MaterialApp(
        home: ScheduleFormScreen(editingSchedule: editingSchedule),
      ),
    );
  }

  testWidgets(
    'Form jadwal baru memakai default 00:00, label baru, tanpa teks petunjuk, '
    'dan hari aktif kosong dalam satu baris',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildForm());
      await tester.pumpAndSettle();

      // Default jam tidur & jam bangun.
      expect(find.text('00:00'), findsNWidgets(2));
      expect(find.text('22:30'), findsNothing);
      expect(find.text('05:30'), findsNothing);

      // Label bagian baru.
      expect(find.text('Musik Tidur'), findsOneWidget);
      expect(find.text('Musik Tidur (Jamendo)'), findsNothing);
      expect(find.text('Alarm Bangun'), findsOneWidget);
      expect(find.text('Nada Alarm'), findsNothing);

      // Teks petunjuk biru sudah dihapus.
      expect(find.text('Ketuk untuk pilih & dengarkan lagu'), findsNothing);
      expect(
        find.text('Ketuk untuk pilih & dengarkan nada alarm'),
        findsNothing,
      );

      // 7 tombol hari tersusun sejajar dalam satu baris.
      final dayTops = <double>[];
      for (final day in SleepSchedule.allDays) {
        final finder = find.text(day);
        expect(finder, findsOneWidget);
        final rect = tester.getRect(finder);
        dayTops.add(rect.top);
      }
      for (var i = 1; i < dayTops.length; i++) {
        expect(dayTops[i], moreOrLessEquals(dayTops.first, epsilon: 0.5));
      }
      expect(tester.takeException(), isNull);

      // Hari aktif default kosong: simpan tanpa memilih hari memunculkan
      // validasi minimal 1 hari aktif dan tidak menutup form.
      final saveButton = find.text('Simpan Jadwal');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.text('Pilih minimal 1 hari aktif.'), findsOneWidget);
      expect(find.text('Tambah Jadwal Tidur'), findsOneWidget);
    },
  );

  testWidgets(
    'Mode edit tetap memuat jam dan hari jadwal yang sedang diedit',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final editing = SleepSchedule(
        id: 'sch-edit',
        label: 'Jadwal Lama',
        bedtime: '21:15',
        waketime: '04:45',
        days: const ['Sen', 'Rab'],
        sleepMusicId: 'itn-1',
        wakeMusicId: 'alarm-1',
        active: true,
      );

      await tester.pumpWidget(buildForm(editingSchedule: editing));
      await tester.pumpAndSettle();

      expect(find.text('Edit Jadwal Tidur'), findsOneWidget);
      expect(find.text('21:15'), findsOneWidget);
      expect(find.text('04:45'), findsOneWidget);
      expect(find.text('00:00'), findsNothing);
    },
  );
}
