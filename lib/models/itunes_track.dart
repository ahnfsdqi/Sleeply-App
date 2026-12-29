/// Model musik Sleeply.
///
/// Nama ItunesTrack dipertahankan sementara agar jadwal dan widget lama tetap
/// kompatibel. Data lagu berasal dari Jamendo atau katalog offline bawaan.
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
    this.isOffline = false,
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

  /// True untuk musik sintetis bawaan Sleeply yang diputar langsung dari
  /// WavSynthesizer tanpa memerlukan jaringan internet.
  final bool isOffline;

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

  /// Lima lagu tidur offline bawaan Sleeply. Semua diputar lokal melalui
  /// WavSynthesizer sehingga tetap berfungsi di Web dan Android tanpa internet.
  static const List<ItunesTrack> builtInOfflineTracks = [
    ItunesTrack(
      id: 'itn-1',
      title: 'Hujan Malam Tenang',
      artist: 'Sleeply Offline',
      query: 'hujan malam tenang rain ambient',
      coverColorHex: 0xFF3CB4E7,
      durationSeconds: 240,
      licenseName: 'Musik Offline Sleeply',
      genres: ['Rain', 'Ambient'],
      isOffline: true,
    ),
    ItunesTrack(
      id: 'itn-2',
      title: 'Ombak Laut Lembut',
      artist: 'Sleeply Offline',
      query: 'ombak laut lembut ocean waves',
      coverColorHex: 0xFF2DD4BF,
      durationSeconds: 300,
      licenseName: 'Musik Offline Sleeply',
      genres: ['Ocean', 'Nature'],
      isOffline: true,
    ),
    ItunesTrack(
      id: 'itn-3',
      title: 'Hutan Malam',
      artist: 'Sleeply Offline',
      query: 'hutan malam forest night crickets',
      coverColorHex: 0xFF22C55E,
      durationSeconds: 240,
      licenseName: 'Musik Offline Sleeply',
      genres: ['Nature', 'Forest'],
      isOffline: true,
    ),
    ItunesTrack(
      id: 'itn-4',
      title: 'Lo-fi Sleep Beats Offline',
      artist: 'Sleeply Offline',
      query: 'lofi sleep beats offline',
      coverColorHex: 0xFFA78BFA,
      durationSeconds: 240,
      licenseName: 'Musik Offline Sleeply',
      genres: ['Lo-fi', 'Chillout'],
      isOffline: true,
    ),
    ItunesTrack(
      id: 'itn-5',
      title: 'Nada Meditasi Hangat',
      artist: 'Sleeply Offline',
      query: 'nada meditasi hangat warm meditation',
      coverColorHex: 0xFFF59E0B,
      durationSeconds: 300,
      licenseName: 'Musik Offline Sleeply',
      genres: ['Meditation', 'Ambient'],
      isOffline: true,
    ),
  ];

  static ItunesTrack? findBuiltInById(String id) {
    for (final track in builtInOfflineTracks) {
      if (track.id == id) return track;
    }
    return null;
  }

  static List<ItunesTrack> defaultCatalog() => builtInOfflineTracks;
}
