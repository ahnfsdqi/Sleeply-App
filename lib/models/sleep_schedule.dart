class SleepSchedule {
  const SleepSchedule({
    required this.id,
    required this.label,
    required this.bedtime,
    required this.waketime,
    required this.days,
    required this.sleepMusicId,
    required this.wakeMusicId,
    required this.active,
    this.updatedAtMs,
  });

  static const List<String> allDays = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  final String id;
  final String label;
  final String bedtime;
  final String waketime;
  final List<String> days;
  final String sleepMusicId;
  final String wakeMusicId;
  final bool active;
  final int? updatedAtMs;

  SleepSchedule copyWith({
    String? id,
    String? label,
    String? bedtime,
    String? waketime,
    List<String>? days,
    String? sleepMusicId,
    String? wakeMusicId,
    bool? active,
    int? updatedAtMs,
  }) {
    return SleepSchedule(
      id: id ?? this.id,
      label: label ?? this.label,
      bedtime: bedtime ?? this.bedtime,
      waketime: waketime ?? this.waketime,
      days: days ?? List<String>.from(this.days),
      sleepMusicId: sleepMusicId ?? this.sleepMusicId,
      wakeMusicId: wakeMusicId ?? this.wakeMusicId,
      active: active ?? this.active,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'bedtime': bedtime,
      'waketime': waketime,
      'days': days,
      'sleepMusicId': sleepMusicId,
      'wakeMusicId': wakeMusicId,
      'active': active,
      'updatedAtMs': updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory SleepSchedule.fromJson(Map<String, dynamic> json, {String? docId}) {
    final rawDays = json['days'];
    final parsedDays = rawDays is List
        ? rawDays.map((e) => e.toString()).toList()
        : <String>[];
    return SleepSchedule(
      id: docId ?? (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      bedtime: (json['bedtime'] as String?) ?? '22:30',
      waketime: (json['waketime'] as String?) ?? '05:30',
      days: parsedDays,
      sleepMusicId: (json['sleepMusicId'] as String?) ?? 'itn-1',
      wakeMusicId: (json['wakeMusicId'] as String?) ?? 'alarm-1',
      active: (json['active'] as bool?) ?? false,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt(),
    );
  }

  static List<SleepSchedule> defaults() {
    return const [
      SleepSchedule(
        id: 'sch-1',
        label: 'Jadwal Kuliah',
        bedtime: '22:30',
        waketime: '05:30',
        days: ['Sen', 'Sel', 'Rab', 'Kam', 'Jum'],
        sleepMusicId: 'itn-1',
        wakeMusicId: 'alarm-1',
        active: true,
      ),
      SleepSchedule(
        id: 'sch-2',
        label: 'Akhir Pekan',
        bedtime: '23:30',
        waketime: '07:00',
        days: ['Sab', 'Min'],
        sleepMusicId: 'itn-5',
        wakeMusicId: 'alarm-2',
        active: false,
      ),
    ];
  }
}
