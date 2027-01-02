import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/sleep_record.dart';
import 'package:sleeply/providers/report_provider.dart';
import 'package:sleeply/services/firestore_service.dart';
import 'package:sleeply/services/local_cache_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReportProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final cache = await LocalCacheService.create();
    provider = ReportProvider(FirestoreService(cache));
  });

  SleepRecord session({
    required String id,
    required DateTime start,
    required String bedtime,
    required String waketime,
    required int minutes,
    required String durationLabel,
    String dateLabel = 'Jum, 1 Jan 2027',
    String shortDay = 'Jum',
  }) {
    return SleepRecord(
      id: id,
      timestamp: start.millisecondsSinceEpoch,
      dateLabel: dateLabel,
      shortDay: shortDay,
      bedtime: bedtime,
      waketime: waketime,
      durationHours: minutes / 60.0,
      durationLabel: durationLabel,
    );
  }

  test(
    'Dua sesi dalam satu hari memakai rentang sesi terlama dan label multi-sesi',
    () {
      // Sesi sore singkat: 19:40 - 20:02 (0j 22m).
      provider.addLocalRecord(
        session(
          id: 'short',
          start: DateTime(2027, 1, 1, 19, 40),
          bedtime: '19:40',
          waketime: '20:02',
          minutes: 22,
          durationLabel: '0j 22m',
        ),
      );
      // Sesi tidur utama: 23:45 - 07:04 (7j 19m).
      provider.addLocalRecord(
        session(
          id: 'main',
          start: DateTime(2027, 1, 1, 23, 45),
          bedtime: '23:45',
          waketime: '07:04',
          minutes: 7 * 60 + 19,
          durationLabel: '7j 19m',
        ),
      );
      provider.applyPeriod(
        ReportPeriodPreset.all,
        DateTime(2027, 1, 1),
        DateTime(2027, 1, 1),
      );

      final records = provider.periodRecordsChronological;
      expect(records, hasLength(1));

      final day = records.single;
      expect(day.sessionCount, 2);
      expect(day.isMultiSession, isTrue);
      // Rentang jam mengikuti sesi tidur utama (durasi terpanjang), bukan
      // gabungan startTime sesi pertama dan endTime sesi terakhir.
      expect(day.bedtime, '23:45');
      expect(day.waketime, '07:04');
      // Total durasi tetap gabungan seluruh sesi hari itu.
      expect(day.durationHours, closeTo((7 * 60 + 41) / 60.0, 0.0001));
      expect(day.durationLabel, '7j 41m');
      expect(day.mainDurationLabel, '7j 19m');
      expect(day.dailyDurationLabel, '7j 41m (2 sesi)');
      expect(
        day.primarySessionRangeLabel,
        'Utama: 23:45 - 07:04 (7j 19m)',
      );

      final summary = provider.summaryForPeriod(8.0);
      expect(summary.totalDays, 1);
      expect(summary.totalHours, closeTo((7 * 60 + 41) / 60.0, 0.001));
    },
  );

  test('Sesi utama dipilih dari durasi terlama meski bukan sesi terakhir', () {
    // Sesi utama lebih awal secara kronologis: 19:00 - 02:00 (7j 0m).
    provider.addLocalRecord(
      session(
        id: 'main',
        start: DateTime(2027, 1, 1, 19, 0),
        bedtime: '19:00',
        waketime: '02:00',
        minutes: 7 * 60,
        durationLabel: '7j 0m',
      ),
    );
    // Sesi singkat setelahnya (03:00 masih masuk tanggal efektif 1 Jan): 22m.
    provider.addLocalRecord(
      session(
        id: 'short',
        start: DateTime(2027, 1, 2, 3, 0),
        bedtime: '03:00',
        waketime: '03:22',
        minutes: 22,
        durationLabel: '0j 22m',
      ),
    );
    provider.applyPeriod(
      ReportPeriodPreset.all,
      DateTime(2027, 1, 1),
      DateTime(2027, 1, 1),
    );

    final day = provider.periodRecordsChronological.single;
    expect(day.sessionCount, 2);
    expect(day.bedtime, '19:00');
    expect(day.waketime, '02:00');
    expect(day.durationLabel, '7j 22m');
    expect(day.mainDurationLabel, '7j 0m');
    expect(day.dailyDurationLabel, '7j 22m (2 sesi)');
    expect(
      day.primarySessionRangeLabel,
      'Utama: 19:00 - 02:00 (7j 0m)',
    );
  });

  test('Satu sesi dalam sehari tetap memakai label rentang biasa', () {
    provider.addLocalRecord(
      session(
        id: 'single',
        start: DateTime(2027, 1, 1, 23, 45),
        bedtime: '23:45',
        waketime: '07:04',
        minutes: 7 * 60 + 19,
        durationLabel: '7j 19m',
      ),
    );
    provider.applyPeriod(
      ReportPeriodPreset.all,
      DateTime(2027, 1, 1),
      DateTime(2027, 1, 1),
    );

    final day = provider.periodRecordsChronological.single;
    expect(day.sessionCount, 1);
    expect(day.isMultiSession, isFalse);
    expect(day.bedtime, '23:45');
    expect(day.waketime, '07:04');
    expect(day.durationLabel, '7j 19m');
    expect(day.dailyDurationLabel, '7j 19m');
    expect(day.primarySessionRangeLabel, '23:45 - 07:04');
  });
}
