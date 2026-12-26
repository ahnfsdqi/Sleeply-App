class ItunesTrack {
  const ItunesTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.query,
    required this.coverColorHex,
    this.artworkUrl100,
    this.previewUrl,
  });

  final String id;
  final String title;
  final String artist;
  final String query;
  final int coverColorHex;
  final String? artworkUrl100;
  final String? previewUrl;

  ItunesTrack copyWith({
    String? artworkUrl100,
    String? previewUrl,
  }) {
    return ItunesTrack(
      id: id,
      title: title,
      artist: artist,
      query: query,
      coverColorHex: coverColorHex,
      artworkUrl100: artworkUrl100 ?? this.artworkUrl100,
      previewUrl: previewUrl ?? this.previewUrl,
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
    );
  }

  static List<ItunesTrack> defaultCatalog() {
    return const [
      ItunesTrack(
        id: 'itn-1',
        title: 'Aku Milikmu',
        artist: 'Dewa 19',
        query: 'Aku Milikmu Dewa 19',
        coverColorHex: 0xFFFF7043,
      ),
      ItunesTrack(
        id: 'itn-2',
        title: '33x',
        artist: 'Perunggu',
        query: '33x Perunggu',
        coverColorHex: 0xFF3CB4E7,
      ),
      ItunesTrack(
        id: 'itn-3',
        title: 'Monolog',
        artist: 'Pamungkas',
        query: 'Monolog Pamungkas',
        coverColorHex: 0xFF7C6AE6,
      ),
      ItunesTrack(
        id: 'itn-4',
        title: 'Tarot',
        artist: '.Feast',
        query: 'Tarot Feast',
        coverColorHex: 0xFF18181B,
      ),
      ItunesTrack(
        id: 'itn-5',
        title: 'Gala Bunga Matahari',
        artist: 'Sal Priadi',
        query: 'Gala Bunga Matahari Sal Priadi',
        coverColorHex: 0xFFFFC815,
      ),
      ItunesTrack(
        id: 'itn-6',
        title: 'Evaluasi',
        artist: 'Hindia',
        query: 'Evaluasi Hindia',
        coverColorHex: 0xFF22C55E,
      ),
      ItunesTrack(
        id: 'itn-7',
        title: 'Everything u are',
        artist: 'Hindia',
        query: 'Everything u are Hindia',
        coverColorHex: 0xFF3CB4E7,
      ),
      ItunesTrack(
        id: 'itn-8',
        title: 'Jakarta Hari ini',
        artist: 'For Revenge',
        query: 'Jakarta Hari ini For Revenge',
        coverColorHex: 0xFFEC4899,
      ),
      ItunesTrack(
        id: 'itn-9',
        title: 'Tampar',
        artist: 'Juicy Luicy',
        query: 'Tampar Juicy Luicy',
        coverColorHex: 0xFFFF7043,
      ),
      ItunesTrack(
        id: 'itn-10',
        title: 'Nina',
        artist: '.Feast',
        query: 'Nina Feast',
        coverColorHex: 0xFF7C6AE6,
      ),
    ];
  }
}
