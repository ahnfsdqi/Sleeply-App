import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/itunes_track.dart';
import 'local_cache_service.dart';

class ItunesService {
  ItunesService(this._cache, {http.Client? client})
      : _client = client ?? http.Client();

  final LocalCacheService _cache;
  final http.Client _client;

  static const Duration apiTimeout = Duration(seconds: 3);

  Future<ItunesTrack> enrichTrack(ItunesTrack track) async {
    if (track.previewUrl != null &&
        track.previewUrl!.isNotEmpty &&
        track.artworkUrl100 != null) {
      return track;
    }

    try {
      final term = track.query.isNotEmpty
          ? track.query
          : '${track.title} ${track.artist}';
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': term,
        'media': 'music',
        'entity': 'song',
        'country': 'ID',
        'limit': '8',
      });

      final response = await _client.get(uri).timeout(apiTimeout);
      if (response.statusCode != 200) return track;

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final results = (body['results'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();

      String clean(String? s) => (s ?? '')
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
          .trim();

      final targetArtist = clean(track.artist).split(' ').first;
      final targetTitle = clean(track.title).split(' ').first;

      Map<String, dynamic>? matched;
      for (final r in results) {
        final preview = r['previewUrl'] as String?;
        if (preview == null || preview.isEmpty) continue;
        if (clean(r['artistName'] as String?).contains(targetArtist) &&
            clean(r['trackName'] as String?).contains(targetTitle)) {
          matched = r;
          break;
        }
      }
      matched ??= results.cast<Map<String, dynamic>?>().firstWhere(
            (r) =>
                (r?['previewUrl'] as String?)?.isNotEmpty == true &&
                clean(r?['artistName'] as String?).contains(targetArtist),
            orElse: () => null,
          );
      matched ??= results.cast<Map<String, dynamic>?>().firstWhere(
            (r) => (r?['previewUrl'] as String?)?.isNotEmpty == true,
            orElse: () => null,
          );

      if (matched != null) {
        final updated = track.copyWith(
          previewUrl: matched['previewUrl'] as String?,
          artworkUrl100: matched['artworkUrl100'] as String?,
        );
        final catalog = _cache.getItunesCatalog();
        final nextCatalog = catalog
            .map((item) => item.id == updated.id ? updated : item)
            .toList();
        await _cache.saveItunesCatalog(nextCatalog);
        return updated;
      }
    } catch (_) {
      // Timeout atau offline ditangani oleh caller via fallback audio lokal (BB-09).
    }
    return track;
  }

  /// Pencarian lagu bebas di iTunes Search API untuk katalog tambahan.
  Future<List<ItunesTrack>> searchSongs(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return _cache.getItunesCatalog();

    final uri = Uri.https('itunes.apple.com', '/search', {
      'term': trimmed,
      'media': 'music',
      'entity': 'song',
      'country': 'ID',
      'limit': '12',
    });

    final response = await _client.get(uri).timeout(apiTimeout);
    if (response.statusCode != 200) {
      throw Exception('Gagal menghubungi iTunes API (${response.statusCode})');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final results = (body['results'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .where((r) => (r['previewUrl'] as String?)?.isNotEmpty == true)
        .toList();

    return results.map((r) {
      final trackId = r['trackId']?.toString() ?? DateTime.now().toString();
      return ItunesTrack(
        id: 'itn-search-$trackId',
        title: (r['trackName'] as String?) ?? 'Tanpa Judul',
        artist: (r['artistName'] as String?) ?? 'Artis Tidak Diketahui',
        query: trimmed,
        coverColorHex: 0xFF3CB4E7,
        artworkUrl100: r['artworkUrl100'] as String?,
        previewUrl: r['previewUrl'] as String?,
      );
    }).toList();
  }
}
