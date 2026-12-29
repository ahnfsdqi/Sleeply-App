import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/itunes_track.dart';
import 'local_cache_service.dart';

/// Service katalog musik Jamendo.
///
/// Nama class dan file dipertahankan untuk kompatibilitas dengan
/// SleepAudioService serta ScheduleProvider yang sudah ada.
class ItunesService {
  ItunesService(
    this._cache, {
    http.Client? client,
    String? clientId,
  })  : _client = client ?? http.Client(),
        _clientId = clientId ??
            const String.fromEnvironment(
              'JAMENDO_CLIENT_ID',
              defaultValue: '430da60c',
            );

  final LocalCacheService _cache;
  final http.Client _client;
  final String _clientId;
  Future<void>? _legacyCacheCleanup;

  Future<void> _clearLegacyCacheOnce() {
    return _legacyCacheCleanup ??= _cache.clearLegacyItunesCatalog();
  }

  static const Duration apiTimeout = Duration(seconds: 15);
  static const String _defaultSearch = 'lofi sleep instrumental beats';
  static const String _apiHost = 'api.jamendo.com';
  static const String _apiPath = '/v3.0/tracks/';
  static const String _trackPrefix = 'jamendo-';

  /// Katalog offline bawaan yang selalu tersedia di Web maupun Android.
  static List<ItunesTrack> get builtInOfflineTracks =>
      List.unmodifiable(ItunesTrack.builtInOfflineTracks);

  List<ItunesTrack> _offlineFallbackTracks() =>
      List<ItunesTrack>.from(ItunesTrack.builtInOfflineTracks);

  Uri _buildUri(Map<String, String> parameters) {
    if (_clientId.trim().isEmpty) {
      throw Exception('Client ID Jamendo belum dikonfigurasi.');
    }

    return Uri.https(_apiHost, _apiPath, {
      'client_id': _clientId,
      'format': 'json',
      ...parameters,
    });
  }

  Future<Map<String, dynamic>> _request(
    Map<String, String> parameters,
  ) async {
    final uri = _buildUri(parameters);
    final response = await _client.get(uri).timeout(apiTimeout);

    if (response.statusCode != 200) {
      throw Exception('Jamendo API mengembalikan HTTP ${response.statusCode}.');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Format respons Jamendo tidak dikenali.');
    }

    final headers = decoded['headers'];
    if (headers is Map<String, dynamic>) {
      final status = headers['status']?.toString();
      final code = (headers['code'] as num?)?.toInt();
      final message = headers['error_message']?.toString() ?? '';

      if (status != 'success' || (code != null && code != 0)) {
        throw Exception(
          message.isNotEmpty ? message : 'Permintaan Jamendo gagal.',
        );
      }
    }

    return decoded;
  }

  /// Mencari musik instrumental dengan nuansa lo-fi / chill hip-hop.
  ///
  /// Hasil hanya disimpan di memori aplikasi. URL audio tidak disimpan
  /// ke SharedPreferences dan tidak diunduh untuk penggunaan offline.
  Future<List<ItunesTrack>> searchSongs(String query) async {
    try {
      await _clearLegacyCacheOnce();
    } catch (_) {
      // Cache lama tidak menghalangi pemutaran katalog offline.
    }

    final trimmed = query.trim();
    final parameters = <String, String>{
      'limit': '30',
      'fuzzytags': 'lofi hiphop chill beats',
      'vocalinstrumental': 'instrumental',
      'speed': 'low medium',
      'durationbetween': '120_300',
      'audioformat': 'mp32',
      'include': 'licenses musicinfo',
      'imagesize': '100',
    };

    // Untuk rekomendasi awal, gunakan query tag yang sudah diuji.
    // Untuk pencarian manual, tambahkan kata pencarian dari pengguna.
    if (trimmed.isNotEmpty) {
      parameters['search'] = trimmed;
    }

    try {
      var body = await _request(parameters);
      var rawResults = _readResults(body);
      var tracks = _parseAndFilter(rawResults, query: trimmed);

      // Fallback pencarian: apabila kombinasi search dan fuzzytags terlalu
      // ketat, ulangi pencarian berdasarkan kata pengguna dengan filter
      // instrumental, tempo, durasi, dan metadata lisensi tetap diterapkan.
      if (tracks.isEmpty && trimmed.isNotEmpty) {
        body = await _request({
          'limit': '30',
          'search': trimmed,
          'vocalinstrumental': 'instrumental',
          'speed': 'low medium',
          'durationbetween': '120_300',
          'audioformat': 'mp32',
          'include': 'licenses musicinfo',
          'imagesize': '100',
        });
        rawResults = _readResults(body);
        tracks = _parseAndFilter(
          rawResults,
          query: trimmed,
          requireStyleTag: true,
        );
      }

      if (tracks.isEmpty) {
        return _offlineFallbackTracks();
      }

      tracks.sort((a, b) => _styleScore(b).compareTo(_styleScore(a)));
      return tracks;
    } catch (_) {
      // Termasuk kegagalan jaringan, timeout, CORS di Web, atau respons kosong.
      // Pengguna tetap mendapatkan lima musik tidur offline bawaan Sleeply.
      return _offlineFallbackTracks();
    }
  }

  /// Mengambil kembali satu lagu berdasarkan ID Jamendo yang tersimpan
  /// di jadwal. Audio tetap diambil ulang dari server, bukan cache lokal.
  Future<ItunesTrack?> getTrackById(String trackId) async {
    final builtIn = ItunesTrack.findBuiltInById(trackId);
    if (builtIn != null) return builtIn;

    try {
      await _clearLegacyCacheOnce();
    } catch (_) {
      return null;
    }
    if (!trackId.startsWith(_trackPrefix)) return null;

    final rawId = trackId.substring(_trackPrefix.length);
    if (rawId.isEmpty || int.tryParse(rawId) == null) return null;

    try {
      final body = await _request({
        'id': rawId,
        'limit': '1',
        'audioformat': 'mp32',
        'include': 'licenses musicinfo',
        'imagesize': '100',
      });

      final results = _readResults(body);
      if (results.isEmpty) return null;
      return _trackFromJson(
        results.first,
        query: 'lofi sleep instrumental beats',
      );
    } catch (_) {
      return null;
    }
  }

  /// Mengisi URL streaming untuk lagu yang sudah tersimpan di jadwal.
  /// ID lama akan diarahkan ke musik offline bawaan atau rekomendasi Jamendo.
  Future<ItunesTrack> enrichTrack(ItunesTrack track) async {
    if (track.isOffline) return track;

    final builtIn = ItunesTrack.findBuiltInById(track.id);
    if (builtIn != null) return builtIn;

    final currentUrl = track.previewUrl?.trim();
    if (currentUrl != null && currentUrl.isNotEmpty) return track;

    try {
      if (track.id.startsWith(_trackPrefix)) {
        final found = await getTrackById(track.id);
        if (found != null) return found;
      }

      final recommendations = await searchSongs('');
      if (recommendations.isNotEmpty) return recommendations.first;
    } catch (_) {
      // Audio service akan menjalankan fallback lokal jika jaringan gagal.
    }

    return track;
  }

  List<Map<String, dynamic>> _readResults(Map<String, dynamic> body) {
    final values = body['results'];
    if (values is! List) return const [];
    return values.whereType<Map<String, dynamic>>().toList();
  }

  List<ItunesTrack> _parseAndFilter(
    List<Map<String, dynamic>> results, {
    required String query,
    bool requireStyleTag = true,
  }) {
    final tracks = <ItunesTrack>[];

    for (final item in results) {
      final track = _trackFromJson(item, query: query);
      if (track == null) continue;
      if (track.durationSeconds < 120 || track.durationSeconds > 300) continue;
      if (track.previewUrl == null || track.previewUrl!.isEmpty) continue;
      if (track.trackPageUrl == null || track.trackPageUrl!.isEmpty) continue;
      if (track.licenseUrl == null || track.licenseUrl!.isEmpty) continue;

      final styleWords = <String>{
        ...track.genres.map((value) => value.toLowerCase()),
        track.title.toLowerCase(),
      };
      final hasStyleTag = styleWords.any((value) =>
          value.contains('hiphop') ||
          value.contains('hip-hop') ||
          value.contains('chillout') ||
          value.contains('downtempo') ||
          value.contains('lofi') ||
          value.contains('lo-fi'));

      if (requireStyleTag && !hasStyleTag) continue;
      tracks.add(track);
    }

    return tracks;
  }

  ItunesTrack? _trackFromJson(
    Map<String, dynamic> json, {
    required String query,
  }) {
    final rawId = json['id']?.toString();
    final audio = json['audio']?.toString();
    final title = json['name']?.toString();
    final artist = json['artist_name']?.toString();
    final duration = (json['duration'] as num?)?.toInt() ?? 0;
    final image = (json['image'] ?? json['album_image'])?.toString();
    final licenseUrlRaw = json['license_ccurl']?.toString();
    final shareUrl = json['shareurl']?.toString();

    if (rawId == null || rawId.isEmpty ||
        audio == null || audio.isEmpty ||
        title == null || title.isEmpty ||
        artist == null || artist.isEmpty) {
      return null;
    }

    final parsedAudio = Uri.tryParse(audio);
    if (parsedAudio == null || parsedAudio.scheme != 'https') return null;

    final musicInfo = json['musicinfo'];
    final info = musicInfo is Map<String, dynamic>
        ? musicInfo
        : const <String, dynamic>{};
    final vocalType = info['vocalinstrumental']?.toString().toLowerCase();
    if (vocalType != 'instrumental') return null;

    final tagsValue = info['tags'];
    final tags = tagsValue is Map<String, dynamic>
        ? tagsValue
        : const <String, dynamic>{};
    final genresValue = tags['genres'];
    final genres = genresValue is List
        ? genresValue.map((value) => value.toString()).toList()
        : <String>[];

    final licenseUrl = _httpsUrl(licenseUrlRaw);
    final pageUrl = _httpsUrl(shareUrl) ??
        'https://www.jamendo.com/track/$rawId';

    return ItunesTrack(
      id: '$_trackPrefix$rawId',
      title: title,
      artist: artist,
      query: query.isEmpty ? _defaultSearch : query,
      coverColorHex: 0xFF3CB4E7,
      artworkUrl100: _httpsUrl(image),
      previewUrl: audio,
      durationSeconds: duration,
      licenseUrl: licenseUrl,
      trackPageUrl: pageUrl,
      licenseName: _formatLicenseName(licenseUrlRaw),
      genres: genres,
      speed: info['speed']?.toString() ?? '',
    );
  }

  String? _httpsUrl(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final cleaned = value.trim().replaceFirst('http://', 'https://');
    final uri = Uri.tryParse(cleaned);
    if (uri == null || (uri.scheme != 'https') || uri.host.isEmpty) {
      return null;
    }
    return cleaned;
  }

  String _formatLicenseName(String? value) {
    if (value == null || value.isEmpty) return 'Creative Commons';
    final parts = Uri.tryParse(value)?.pathSegments
            .where((part) => part.isNotEmpty)
            .toList() ??
        const <String>[];
    final licenseIndex = parts.indexWhere((part) => part.startsWith('by'));
    if (licenseIndex < 0) return 'Creative Commons';

    final code = parts[licenseIndex].toUpperCase();
    final version = licenseIndex + 1 < parts.length
        ? parts[licenseIndex + 1]
        : '';
    return version.isEmpty ? 'CC $code' : 'CC $code $version';
  }

  int _styleScore(ItunesTrack track) {
    final values = <String>[
      track.title.toLowerCase(),
      track.artist.toLowerCase(),
      ...track.genres.map((value) => value.toLowerCase()),
    ].join(' ');

    var score = 0;
    if (values.contains('lofi') || values.contains('lo-fi')) score += 6;
    if (values.contains('hiphop') || values.contains('hip-hop')) score += 5;
    if (values.contains('chillout')) score += 4;
    if (values.contains('downtempo')) score += 4;
    if (values.contains('ambient')) score += 1;
    if (values.contains('beat')) score += 2;
    if (values.contains('sleep')) score += 2;
    if (track.speed == 'low') score += 2;
    if (track.speed == 'medium') score += 1;
    return score;
  }
}
