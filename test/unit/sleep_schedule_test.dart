import 'package:flutter_test/flutter_test.dart';
import 'package:sleeply/models/sleep_schedule.dart';

void main() {
  SleepSchedule schedule({
    String bedtime = '13:45',
    String waketime = '13:50',
    List<String> days = const ['Sen'],
  }) {
    return SleepSchedule(
      id: 'sch-1',
      label: 'Jadwal Uji',
      bedtime: bedtime,
      waketime: waketime,
      days: days,
      sleepMusicId: 'itn-1',
      wakeMusicId: 'alarm-1',
      active: true,
    );
  }

  group('Waktu aktif berikutnya sesuai hari aktif', () {
    test('hari ini tercentang dan belum lewat menampilkan "Hari ini, HH:mm"',
        () {
      // Senin 5 Jan 2026 12:00, tidur Senin 13:45.
      final now = DateTime(2026, 1, 5, 12, 0);
      final sched = schedule(days: const ['Sen']);

      expect(sched.nextActivationAt(now), DateTime(2026, 1, 5, 13, 45));
      expect(sched.nextActivationLabel(now), 'Hari ini, 13:45');
    });

    test('hari ini tidak tercentang menampilkan hari aktif terdekat', () {
      // Senin 12:00, jadwal hanya Selasa 13:45.
      final now = DateTime(2026, 1, 5, 12, 0);
      final sched = schedule(days: const ['Sel']);

      expect(sched.nextActivationAt(now), DateTime(2026, 1, 6, 13, 45));
      expect(sched.nextActivationLabel(now), 'Sel, 13:45');
    });

    test('hari ini tercentang tetapi jam sudah lewat pindah ke minggu depan',
        () {
      // Senin 14:00, jadwal Senin 13:45 sudah lewat.
      final now = DateTime(2026, 1, 5, 14, 0);
      final sched = schedule(days: const ['Sen']);

      expect(sched.nextActivationAt(now), DateTime(2026, 1, 12, 13, 45));
      expect(sched.nextActivationLabel(now), 'Sen, 13:45');
    });

    test('tepat pada jam tidur dianggap sudah mulai dan pindah kemunculan '
        'berikutnya', () {
      final now = DateTime(2026, 1, 5, 13, 45);
      final sched = schedule(days: const ['Sen', 'Rab']);

      expect(sched.nextActivationAt(now), DateTime(2026, 1, 7, 13, 45));
      expect(sched.nextActivationLabel(now), 'Rab, 13:45');
    });

    test('menerima label hari lengkap dan daftar hari kosong berarti tiap hari',
        () {
      final now = DateTime(2026, 1, 5, 12, 0);

      expect(
        schedule(days: const ['Senin']).nextActivationLabel(now),
        'Hari ini, 13:45',
      );
      expect(
        schedule(days: const []).nextActivationLabel(now),
        'Hari ini, 13:45',
      );
    });

    test('format jam tidak valid menghasilkan null', () {
      final now = DateTime(2026, 1, 5, 12, 0);

      expect(schedule(bedtime: '25:99').nextActivationAt(now), isNull);
      expect(schedule(bedtime: 'abc').nextActivationLabel(now),
          'Tidak ada hari aktif');
    });
  });
}
