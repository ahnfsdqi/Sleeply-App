import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/sleep_record.dart';
import 'package:sleeply/providers/auth_provider.dart';
import 'package:sleeply/providers/report_provider.dart';
import 'package:sleeply/providers/settings_provider.dart';
import 'package:sleeply/screens/report_screen.dart';
import 'package:sleeply/services/auth_service.dart';
import 'package:sleeply/services/device_admin_service.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/local_cache_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalCacheService cache;
  late ReportProvider reportProvider;
  late SettingsProvider settingsProvider;
  late AuthProvider authProvider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = await LocalCacheService.create();
    final firestore = FirestoreService(cache);
    reportProvider = ReportProvider(firestore);
    settingsProvider = SettingsProvider(cache, DeviceAdminService());
    authProvider = AuthProvider(AuthService(cache), cache);
  });

  Widget buildApp() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
        ChangeNotifierProvider<ReportProvider>.value(value: reportProvider),
      ],
      child: const MaterialApp(
        home: Scaffold(body: ReportScreen()),
      ),
    );
  }

  testWidgets(
    'Laporan kosong menampilkan "-" pada seluruh ringkasan tanpa overflow/error',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Tidak ada exception/overflow saat dirender.
      expect(tester.takeException(), isNull);

      expect(find.text('Laporan Tidur'), findsOneWidget);
      expect(find.text('TIDUR TERLAMA'), findsOneWidget);
      expect(find.text('TIDUR TERSINGKAT'), findsOneWidget);
      expect(find.text('Rata-Rata'), findsOneWidget);
      expect(find.text('Total 7 Hari'), findsOneWidget);
      expect(find.text('Capai Target'), findsOneWidget);

      // Enam nilai ringkasan kosong: terlamal, tersingkat, rata-rata, total,
      // capai target, dan detail sesi terpilih.
      expect(find.text('-'), findsNWidgets(6));
      expect(find.text('Belum ada data'), findsNWidgets(2));
      expect(find.text('Belum ada catatan tidur pada periode yang dipilih.'),
          findsOneWidget);
      expect(find.text('Tidak ada data tidur pada periode ini'), findsOneWidget);
      expect(find.text('Target 8 Jam'), findsOneWidget);
      expect(find.text('Belum ada data'), findsNWidgets(2));
    },
  );

  testWidgets(
    'Laporan berisi data menampilkan ringkasan nyata, bukan "-"',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      expect(find.text('-'), findsNWidgets(6));

      reportProvider.addLocalRecord(
        SleepRecord(
          id: 'rec-1',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          dateLabel: 'Hari ini',
          shortDay: 'Jum',
          bedtime: '22:00',
          waketime: '05:00',
          durationHours: 7,
          durationLabel: '7j 0m',
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('-'), findsNothing);
      // Terlama, tersingkat, rata-rata, dan total = 7j 0m.
      expect(find.text('7j 0m'), findsNWidgets(4));
      expect(find.text('0 / 1 Hari'), findsOneWidget);
      expect(find.text('--'), findsOneWidget);
      expect(find.text('Belum ada data'), findsNothing);
      expect(find.text('Belum ada catatan tidur pada periode yang dipilih.'),
          findsNothing);
    },
  );
}
