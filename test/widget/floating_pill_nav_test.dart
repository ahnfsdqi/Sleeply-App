import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleeply/widgets/floating_pill_nav.dart';

void main() {
  testWidgets(
    'Navigasi bawah hanya memiliki 4 tab: Dashboard, Jadwal, Riwayat, Pengaturan tanpa Laporan Tidur',
    (tester) async {
      var selected = -1;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: FloatingPillNav(
              currentIndex: 0,
              onSelect: (index) => selected = index,
            ),
          ),
        ),
      );

      expect(find.byTooltip('Dashboard'), findsOneWidget);
      expect(find.byTooltip('Jadwal Tidur'), findsOneWidget);
      expect(find.byTooltip('Riwayat Tidur'), findsOneWidget);
      expect(find.byTooltip('Pengaturan'), findsOneWidget);
      expect(find.byTooltip('Laporan Tidur'), findsNothing);

      await tester.tap(find.byTooltip('Pengaturan'));
      expect(selected, 3);

      await tester.tap(find.byTooltip('Jadwal Tidur'));
      expect(selected, 1);

      await tester.tap(find.byTooltip('Riwayat Tidur'));
      expect(selected, 2);

      await tester.tap(find.byTooltip('Dashboard'));
      expect(selected, 0);
    },
  );
}
