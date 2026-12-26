class WakeAlarmTone {
  const WakeAlarmTone({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.iconKey,
    required this.bgColorHex,
    required this.fgColorHex,
    required this.synthType,
    required this.cycleMs,
  });

  final String id;
  final String title;
  final String subtitle;
  final String iconKey;
  final int bgColorHex;
  final int fgColorHex;
  final String synthType;
  final int cycleMs;

  static const List<WakeAlarmTone> defaultTones = [
    WakeAlarmTone(
      id: 'alarm-1',
      title: 'Sirine Darurat (Emergency Siren)',
      subtitle: 'Frekuensi naik-turun tajam pemicu kewaspadaan',
      iconKey: 'siren',
      bgColorHex: 0xFFFF7043,
      fgColorHex: 0xFFFFFFFF,
      synthType: 'emergency-siren',
      cycleMs: 1850,
    ),
    WakeAlarmTone(
      id: 'alarm-2',
      title: 'Bip Radar Militer (Radar Beep)',
      subtitle: 'Beep berulang tempo cepat & nyaring',
      iconKey: 'radar',
      bgColorHex: 0xFF3CB4E7,
      fgColorHex: 0xFFFFFFFF,
      synthType: 'radar-beep',
      cycleMs: 1450,
    ),
    WakeAlarmTone(
      id: 'alarm-3',
      title: 'Bel Sekolah Klasik (School Bell)',
      subtitle: 'Dering logam bergetar keras tanpa jeda',
      iconKey: 'bellRing',
      bgColorHex: 0xFFFFC815,
      fgColorHex: 0xFF18181B,
      synthType: 'school-bell',
      cycleMs: 1650,
    ),
    WakeAlarmTone(
      id: 'alarm-4',
      title: 'Klakson Kapal Laut (Foghorn Blast)',
      subtitle: 'Suara bass berat menggema keras',
      iconKey: 'ship',
      bgColorHex: 0xFF7C6AE6,
      fgColorHex: 0xFFFFFFFF,
      synthType: 'foghorn-blast',
      cycleMs: 2250,
    ),
    WakeAlarmTone(
      id: 'alarm-5',
      title: 'Jam Weker Jadul (Twin Bell Clock)',
      subtitle: 'Palu besi memukul dua lonceng cepat',
      iconKey: 'alarmClock',
      bgColorHex: 0xFFFF7043,
      fgColorHex: 0xFFFFFFFF,
      synthType: 'twin-bell-clock',
      cycleMs: 1550,
    ),
    WakeAlarmTone(
      id: 'alarm-6',
      title: 'Terompet Bangun Pagi (Military Bugle)',
      subtitle: 'Tiupan terompet barak militer menghentak',
      iconKey: 'megaphone',
      bgColorHex: 0xFFFFC815,
      fgColorHex: 0xFF18181B,
      synthType: 'military-bugle',
      cycleMs: 2600,
    ),
    WakeAlarmTone(
      id: 'alarm-7',
      title: 'Kicau Ayam Jantan (Rooster Crow)',
      subtitle: 'Kokok ayam nyaring melengking tinggi',
      iconKey: 'sunrise',
      bgColorHex: 0xFF22C55E,
      fgColorHex: 0xFFFFFFFF,
      synthType: 'rooster-crow',
      cycleMs: 2350,
    ),
    WakeAlarmTone(
      id: 'alarm-8',
      title: 'Alarm Kebakaran (Fire Alarm)',
      subtitle: 'Dentingan elektronik frekuensi tinggi',
      iconKey: 'flame',
      bgColorHex: 0xFFFF7043,
      fgColorHex: 0xFFFFFFFF,
      synthType: 'fire-alarm',
      cycleMs: 2200,
    ),
    WakeAlarmTone(
      id: 'alarm-9',
      title: 'Dentang Gong Besar (Temple Gong)',
      subtitle: 'Pukulan gong logam berat bergetar panjang',
      iconKey: 'disc',
      bgColorHex: 0xFF7C6AE6,
      fgColorHex: 0xFFFFFFFF,
      synthType: 'temple-gong',
      cycleMs: 2900,
    ),
    WakeAlarmTone(
      id: 'alarm-10',
      title: 'Drum & Simbal Menghentak (Wake Up Drums)',
      subtitle: 'Ketukan drum cepat & hentakan simbal keras',
      iconKey: 'drum',
      bgColorHex: 0xFF3CB4E7,
      fgColorHex: 0xFFFFFFFF,
      synthType: 'wake-up-drums',
      cycleMs: 1600,
    ),
  ];

  static WakeAlarmTone byId(String id) {
    return defaultTones.firstWhere(
      (tone) => tone.id == id,
      orElse: () => defaultTones.first,
    );
  }
}
