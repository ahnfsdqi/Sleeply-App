import 'package:flutter_test/flutter_test.dart';
import 'package:sleeply/models/sleep_record.dart';
import 'package:sleeply/models/sleep_schedule.dart';
import 'package:sleeply/utils/sleep_validators.dart';

void main() {
  group('BB-01: Validasi Form', () {
    test('Email & Password validation', () {
      expect(SleepValidators.validateEmail('invalid-email'), isNotNull);
      expect(
        SleepValidators.validateEmail('mahasiswa@unida.gontor.ac.id'),
        isNull,
      );
      expect(SleepValidators.validatePassword('123'), isNotNull);
      expect(SleepValidators.validatePassword('sleeply2026'), isNull);
    });

    test('Schedule label, days, and equal times validation', () {
      expect(SleepValidators.validateScheduleLabel('  '), isNotNull);
      expect(SleepValidators.validateScheduleLabel('Jadwal Kuliah'), isNull);
      expect(SleepValidators.validateScheduleDays(const []), isNotNull);
      expect(SleepValidators.validateScheduleDays(const ['Sen']), isNull);
      expect(
        SleepValidators.validateScheduleTimes('22:30', '22:30'),
        isNotNull,
      );
      expect(SleepValidators.validateScheduleTimes('22:30', '05:30'), isNull);
    });
  });

  group('BB-02: Cutoff Hari Tidur 04:00 Pagi', () {
    test('Jam 00:00 - 03:59 masuk tanggal malam sebelumnya', () {
      final lateNight = DateTime(2026, 12, 8, 1, 30);
      final effective = SleepValidators.getEffectiveSleepDate(lateNight);
      expect(effective.day, 7);
      expect(effective.month, 12);
    });

    test('Jam >= 04:00 tetap di hari yang sama', () {
      final morning = DateTime(2026, 12, 8, 4, 0);
      final effective = SleepValidators.getEffectiveSleepDate(morning);
      expect(effective.day, 8);
    });
  });

  group('BB-03: Deteksi Jadwal Bertabrakan', () {
    const existing = [
      SleepSchedule(
        id: 'sch-1',
        label: 'Jadwal Kuliah',
        bedtime: '22:30',
        waketime: '05:30',
        days: ['Sen', 'Sel'],
        sleepMusicId: 'itn-1',
        wakeMusicId: 'alarm-1',
        active: true,
      ),
    ];

    test('Menolak jadwal aktif yang bertabrakan di hari yang sama', () {
      const overlapping = SleepSchedule(
        id: 'sch-2',
        label: 'Jadwal Bentrok',
        bedtime: '23:00',
        waketime: '06:00',
        days: ['Sel'],
        sleepMusicId: 'itn-1',
        wakeMusicId: 'alarm-1',
        active: true,
      );
      expect(
        SleepValidators.findConflictingSchedule(overlapping, existing),
        isNotNull,
      );
    });

    test('Mengizinkan jadwal aktif di hari berbeda tanpa tabrakan', () {
      const nonOverlapping = SleepSchedule(
        id: 'sch-3',
        label: 'Akhir Pekan',
        bedtime: '23:00',
        waketime: '07:00',
        days: ['Sab', 'Min'],
        sleepMusicId: 'itn-5',
        wakeMusicId: 'alarm-2',
        active: true,
      );
      expect(
        SleepValidators.findConflictingSchedule(nonOverlapping, existing),
        isNull,
      );
    });
  });

  group('BB-04: Batas Target Durasi Tidur 4-8 Jam', () {
    test('Mengunci maksimal 08:00 dan minimal 04:00', () {
      expect(SleepValidators.clampSleepGoal(8, 45), 8.0);
      expect(SleepValidators.clampSleepGoal(2, 30), 4.0);
      expect(SleepValidators.clampSleepGoal(7, 30), 7.5);
    });
  });

  group('BB-05 & BB-11: Math Unlock Lembur vs Bangun Awal', () {
    test('Deteksi lembur < 60 menit dan bangun awal >= 60 menit', () {
      expect(SleepValidators.isOvertimeCancel(45), isTrue);
      expect(SleepValidators.isEarlyWake(45), isFalse);
      expect(SleepValidators.isOvertimeCancel(60), isFalse);
      expect(SleepValidators.isEarlyWake(60), isTrue);
      expect(
        SleepValidators.calculateMinutesBetweenTimes('22:30', '05:30'),
        420,
      );
    });
  });

  group('Aturan minimum 15 menit untuk catatan tidur', () {
    test('Sesi di bawah 15 menit tidak dihitung sebagai catatan tidur', () {
      expect(SleepValidators.isRecordableSleepSession(0), isFalse);
      expect(SleepValidators.isRecordableSleepSession(14), isFalse);
      expect(SleepValidators.isRecordableSleepSession(15), isTrue);
      expect(SleepValidators.isRecordableSleepSession(90), isTrue);
    });
  });

  group('BB-10: Guard Clause Laporan Kosong', () {
    test('0 data menghasilkan 0.0 tanpa NaN', () {
      final summary = ReportSummary.fromRecords(const <SleepRecord>[], 8.0);
      expect(summary.averageHours, 0.0);
      expect(summary.totalHours, 0.0);
      expect(summary.targetPercentage, 0.0);
      expect(summary.longestRecord, isNull);
      expect(summary.shortestRecord, isNull);
    });
  });

  group('Agregasi laporan per tanggal tidur efektif', () {
    SleepRecord record({
      required String id,
      required DateTime time,
      required double hours,
      bool cancelled = false,
    }) {
      return SleepRecord(
        id: id,
        timestamp: time.millisecondsSinceEpoch,
        dateLabel: 'Sen, 5 Jan 2026',
        shortDay: 'Sen',
        bedtime: '22:30',
        waketime: '05:30',
        durationHours: hours,
        durationLabel: '${hours.round()}j 0m',
        cancelled: cancelled,
      );
    }

    test('Sesi pada tanggal sama digabung menjadi satu batang harian', () {
      final records = [
        record(id: 'a', time: DateTime(2026, 1, 5, 22, 30), hours: 4.0),
        record(id: 'b', time: DateTime(2026, 1, 6, 0, 30), hours: 2.0),
        record(id: 'c', time: DateTime(2026, 1, 6, 2, 15), hours: 1.0),
      ];

      final grouped = groupSleepRecordsByDate(records);
      expect(grouped, hasLength(1));
      expect(grouped.single.durationHours, 7.0);
      expect(grouped.single.shortDay, 'Sen');

      final summary = ReportSummary.fromRecords(records, 8.0);
      expect(summary.totalDays, 1);
      expect(summary.targetDays, 0);
      expect(summary.totalHours, 7.0);
    });

    test('Dua tanggal berbeda tetap menjadi dua hari target', () {
      final records = [
        record(id: 'a', time: DateTime(2026, 1, 5, 22, 30), hours: 5.0),
        record(id: 'b', time: DateTime(2026, 1, 6, 1, 0), hours: 2.0),
        record(id: 'c', time: DateTime(2026, 1, 6, 22, 30), hours: 6.0),
      ];

      final grouped = groupSleepRecordsByDate(records);
      expect(grouped, hasLength(2));
      expect(grouped[0].durationHours, 7.0);
      expect(grouped[1].durationHours, 6.0);

      final summary = ReportSummary.fromRecords(records, 7.0);
      expect(summary.totalDays, 2);
      expect(summary.targetDays, 1);
    });
  });
}
