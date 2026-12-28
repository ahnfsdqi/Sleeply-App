/// Model musik Sleeply.
///
/// Nama ItunesTrack dipertahankan sementara agar jadwal dan widget lama tetap
/// kompatibel. Data lagu sekarang berasal dari Jamendo, bukan iTunes.
class ItunesTrack {
  const ItunesTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.query,
    required this.coverColorHex,
    this.artworkUrl100,
    this.previewUrl,
    this.durationSeconds = 0,
    this.licenseUrl,
    this.trackPageUrl,
    this.licenseName,
    this.genres = const [],
    this.speed = '',
  });

  final String id;
  final String title;
  final String artist;
  final String query;
  final int coverColorHex;
  final String? artworkUrl100;

  /// URL streaming Jamendo. Nama previewUrl dipertahankan agar
  /// SleepAudioService yang sudah ada tidak perlu dirombak.
  final String? previewUrl;

  final int durationSeconds;
  final String? licenseUrl;
  final String? trackPageUrl;
  final String? licenseName;
  final List<String> genres;
  final String speed;

  String get durationLabel {
    if (durationSeconds <= 0) return 'Durasi tidak diketahui';
    final minutes = durationSeconds ~/ 60;
    final seconds = (durationSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String get genreLabel {
    if (genres.isEmpty) return 'Instrumental';
    return genres.take(2).map((genre) {
      switch (genre.toLowerCase()) {
        case 'hiphop':
          return 'Hip-hop';
        case 'chillout':
          return 'Chillout';
        case 'downtempo':
          return 'Downtempo';
        default:
          return genre[0].toUpperCase() + genre.substring(1);
      }
    }).join(' · ');
  }

  ItunesTrack copyWith({
    String? artworkUrl100,
    String? previewUrl,
    int? durationSeconds,
    String? licenseUrl,
    String? trackPageUrl,
    String? licenseName,
    List<String>? genres,
    String? speed,
  }) {
    return ItunesTrack(
      id: id,
      title: title,
      artist: artist,
      query: query,
      coverColorHex: coverColorHex,
      artworkUrl100: artworkUrl100 ?? this.artworkUrl100,
      previewUrl: previewUrl ?? this.previewUrl,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      licenseUrl: licenseUrl ?? this.licenseUrl,
      trackPageUrl: trackPageUrl ?? this.trackPageUrl,
      licenseName: licenseName ?? this.licenseName,
      genres: genres ?? this.genres,
      speed: speed ?? this.speed,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'query': query,
      'coverColorHex': coverColorHex,
      'artworkUrl100': artworkUrl100,
      'previewUrl': previewUrl,
      'durationSeconds': durationSeconds,
      'licenseUrl': licenseUrl,
      'trackPageUrl': trackPageUrl,
      'licenseName': licenseName,
      'genres': genres,
      'speed': speed,
    };
  }

  factory ItunesTrack.fromJson(Map<String, dynamic> json) {
    return ItunesTrack(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      query: (json['query'] as String?) ?? '',
      coverColorHex: (json['coverColorHex'] as num?)?.toInt() ?? 0xFFFF7043,
      artworkUrl100: json['artworkUrl100'] as String?,
      previewUrl: json['previewUrl'] as String?,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      licenseUrl: json['licenseUrl'] as String?,
      trackPageUrl: json['trackPageUrl'] as String?,
      licenseName: json['licenseName'] as String?,
      genres: (json['genres'] as List<dynamic>?)
              ?.map((value) => value.toString())
              .toList() ??
          const [],
      speed: (json['speed'] as String?) ?? '',
    );
  }

  /// Dipakai untuk jadwal lama yang masih menyimpan ID iTunes.
  /// Audio service akan mencari rekomendasi Jamendo saat lagu diputar.
  factory ItunesTrack.placeholder({required String id}) {
    return ItunesTrack(
      id: id,
      title: 'Lo-fi Sleep Beats',
      artist: 'Pilih musik instrumental',
      query: 'lofi sleep instrumental beats',
      coverColorHex: 0xFF3CB4E7,
    );
  }

  /// Tidak lagi mengembalikan katalog lagu iTunes lama.
  static List<ItunesTrack> defaultCatalog() => const [];
}
