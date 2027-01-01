import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/itunes_track.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';

Map<String, dynamic> trackJson({
  String id = '101',
  String name = 'Chill Lofi Night',
  String artist = 'Tester',
  int duration = 180,
  String audio = 'https://prod-1.storage.jamendo.com/?trackid=101&format=mp32',
  String? license = 'https://creativecommons.org/licenses/by/4.0/',
  String? shareUrl = 'https://www.jamendo.com/track/101',
  String? image = 'http://img.example/art.jpg',
  String vocal = 'instrumental',
  String speed = 'low',
  List<String> genres = const ['lofi', 'chillout'],
}) {
  return {
    'id': id,
    'name': name,
    'artist_name': artist,
    'duration': duration,
    'image': image,
    'license_ccurl': license,
    'shareurl': shareUrl,
    'audio': audio,
    'musicinfo': {
      'vocalinstrumental': vocal,
      'speed': speed,
      'tags': {'genres': genres},
    },
  };
}

http.Response okResults(List<Map<String, dynamic>> results) {
  return http.Response(
    jsonEncode({
      'headers': {'status': 'success', 'code': 0},
      'results': results,
    }),
    200,
    headers: {'content-type': 'application/json'},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalCacheService cache;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = await LocalCacheService.create();
  });

  ItunesService serviceWith(
    Future<http.Response> Function(http.Request request) handler, {
    List<Uri>? requested,
    String clientId = 'test-client',
  }) {
    return ItunesService(
      cache,
      clientId: clientId,
      client: MockClient((request) {
        requested?.add(request.url);
        return handler(request);
      }),
    );
  }

  group('searchSongs (Jamendo)', () {
    test('mengirim parameter filter yang benar dan memetakan hasil', () async {
      final requests = <Uri>[];
      final service = serviceWith(
        (_) async => okResults([trackJson()]),
        requested: requests,
      );

      final tracks = await service.searchSongs('  lofi rain  ');

      expect(requests, hasLength(1));
      final url = requests.single;
      expect(url.scheme, 'https');
      expect(url.host, 'api.jamendo.com');
      expect(url.path, '/v3.0/tracks/');
      expect(url.queryParameters, {
        'client_id': 'test-client',
        'format': 'json',
        'limit': '30',
        'fuzzytags': 'lofi hiphop chill beats',
        'vocalinstrumental': 'instrumental',
        'speed': 'low medium',
        'durationbetween': '120_300',
        'audioformat': 'mp32',
        'include': 'licenses musicinfo',
        'imagesize': '100',
        'search': 'lofi rain',
      });

      expect(tracks, hasLength(1));
      final track = tracks.single;
      expect(track.id, 'jamendo-101');
      expect(track.title, 'Chill Lofi Night');
      expect(track.artist, 'Tester');
      expect(track.query, 'lofi rain');
      expect(track.coverColorHex, 0xFF3CB4E7);
      expect(track.artworkUrl100, 'https://img.example/art.jpg');
      expect(
        track.previewUrl,
        'https://prod-1.storage.jamendo.com/?trackid=101&format=mp32',
      );
      expect(track.durationSeconds, 180);
      expect(track.licenseUrl, 'https://creativecommons.org/licenses/by/4.0/');
      expect(track.trackPageUrl, 'https://www.jamendo.com/track/101');
      expect(track.licenseName, 'CC BY 4.0');
      expect(track.genres, ['lofi', 'chillout']);
      expect(track.speed, 'low');
      expect(track.isOffline, isFalse);
    });

    test('query kosong tidak mengirim parameter search dan menyortir skor gaya',
        () async {
      final requests = <Uri>[];
      final service = serviceWith(
        (_) async => okResults([
          trackJson(
            id: '1',
            name: 'Ambient Sleep',
            genres: ['ambient', 'chillout'],
            speed: 'medium',
          ),
          trackJson(
            id: '2',
            name: 'Lofi Hiphop Beats',
            genres: ['lofi', 'hiphop'],
            speed: 'low',
          ),
        ]),
        requested: requests,
      );

      final tracks = await service.searchSongs('   ');

      expect(requests.single.queryParameters.containsKey('search'), isFalse);
      expect(tracks.map((track) => track.id).toList(), [
        'jamendo-2',
        'jamendo-1',
      ]);
    });

    test('menyaring hasil yang tidak memenuhi syarat durasi, HTTPS, vokal, gaya, dan lisensi',
        () async {
      final service = serviceWith(
        (_) async => okResults([
          trackJson(id: 'ok'),
          trackJson(id: 'pendek', duration: 60),
          trackJson(id: 'panjang', duration: 301),
          trackJson(id: 'http', audio: 'http://insecure.example/a.mp3'),
          trackJson(id: 'vokal', vocal: 'vocal'),
          trackJson(
            id: 'rock',
            name: 'Rock Anthem',
            genres: ['rock'],
          ),
          trackJson(id: 'nolicense', license: null),
          trackJson(id: 'noartist', artist: ''),
        ]),
      );

      final tracks = await service.searchSongs('');

      expect(tracks.map((track) => track.id).toList(), ['jamendo-ok']);
    });

    test('hasil kosong atau tidak valid sepenuhnya jatuh ke katalog offline',
        () async {
      final service = serviceWith(
        (_) async => okResults([
          trackJson(id: 'rock', name: 'Rock', genres: ['rock']),
          trackJson(id: 'pendek', duration: 10),
        ]),
      );

      final tracks = await service.searchSongs('');

      expect(
        tracks.map((track) => track.id).toList(),
        ItunesTrack.builtInOfflineTracks.map((track) => track.id).toList(),
      );
      expect(tracks.every((track) => track.isOffline), isTrue);
    });

    test(
      'pencarian manual tanpa hasil mengulang permintaan tanpa fuzzytags',
      () async {
        final requests = <Uri>[];
        final service = serviceWith(
          (request) async {
            final isFirst = request.url.queryParameters.containsKey('fuzzytags');
            if (isFirst) {
              return okResults(const []);
            }
            return okResults([trackJson(id: '202', name: 'Rainy Lofi')]);
          },
          requested: requests,
        );

        final tracks = await service.searchSongs('rainy lofi');

        expect(requests, hasLength(2));
        expect(requests[0].queryParameters['search'], 'rainy lofi');
        expect(requests[0].queryParameters['fuzzytags'], 'lofi hiphop chill beats');

        final fallbackParams = requests[1].queryParameters;
        expect(fallbackParams.containsKey('fuzzytags'), isFalse);
        expect(fallbackParams['search'], 'rainy lofi');
        expect(fallbackParams['vocalinstrumental'], 'instrumental');
        expect(fallbackParams['speed'], 'low medium');
        expect(fallbackParams['durationbetween'], '120_300');
        expect(fallbackParams['audioformat'], 'mp32');
        expect(fallbackParams['include'], 'licenses musicinfo');

        expect(tracks.map((track) => track.id).toList(), ['jamendo-202']);
        expect(tracks.single.query, 'rainy lofi');
      },
    );

    test('respons HTTP error, status gagal, body rusak, dan exception memakai fallback offline',
        () async {
      final scenarios = <Future<http.Response> Function(http.Request)>[
        (_) async => http.Response('server error', 500),
        (_) async => http.Response(
              jsonEncode({
                'headers': {
                  'status': 'failed',
                  'code': 5,
                  'error_message': 'quota habis',
                },
                'results': [trackJson()],
              }),
              200,
            ),
        (_) async => http.Response('[]', 200),
        (_) async => http.Response('bukan json', 200),
        (_) async => throw http.ClientException('offline'),
      ];

      for (final handler in scenarios) {
        final service = serviceWith(handler);
        final tracks = await service.searchSongs('lofi');
        expect(
          tracks.map((track) => track.id).toList(),
          ItunesTrack.builtInOfflineTracks.map((track) => track.id).toList(),
        );
        expect(tracks.every((track) => track.isOffline), isTrue);
      }
    });
  });

  group('getTrackById', () {
    test('ID offline bawaan dikembalikan tanpa request jaringan', () async {
      final requests = <Uri>[];
      final service = serviceWith(
        (_) async => http.Response('tidak boleh dipanggil', 500),
        requested: requests,
      );

      final track = await service.getTrackById('itn-3');

      expect(track, isNotNull);
      expect(track!.id, 'itn-3');
      expect(track.isOffline, isTrue);
      expect(requests, isEmpty);
    });

    test('ID Jamendo memanggil API dengan parameter id yang benar', () async {
      final requests = <Uri>[];
      final service = serviceWith(
        (_) async => okResults([trackJson(id: '101', duration: 90)]),
        requested: requests,
      );

      final track = await service.getTrackById('jamendo-101');

      expect(requests, hasLength(1));
      final params = requests.single.queryParameters;
      expect(params['id'], '101');
      expect(params['limit'], '1');
      expect(params['audioformat'], 'mp32');
      expect(params['include'], 'licenses musicinfo');
      expect(params['imagesize'], '100');
      expect(track, isNotNull);
      expect(track!.id, 'jamendo-101');
      expect(track.durationSeconds, 90);
    });

    test('ID tidak dikenal / rusak mengembalikan null tanpa request', () async {
      final requests = <Uri>[];
      final service = serviceWith(
        (_) async => okResults([trackJson()]),
        requested: requests,
      );

      expect(await service.getTrackById('jamendo-'), isNull);
      expect(await service.getTrackById('jamendo-abc'), isNull);
      expect(await service.getTrackById('itunes-101'), isNull);
      expect(await service.getTrackById('tidak-dikenal'), isNull);
      expect(requests, isEmpty);
    });

    test('API gagal atau kosong mengembalikan null', () async {
      final empty = serviceWith((_) async => okResults(const []));
      expect(await empty.getTrackById('jamendo-101'), isNull);

      final failing = serviceWith((_) async => http.Response('error', 500));
      expect(await failing.getTrackById('jamendo-101'), isNull);

      final throwing = serviceWith(
        (_) async => throw http.ClientException('offline'),
      );
      expect(await throwing.getTrackById('jamendo-101'), isNull);
    });
  });

  group('enrichTrack', () {
    test('lagu offline dan lagu dengan previewUrl dikembalikan tanpa request',
        () async {
      final requests = <Uri>[];
      final service = serviceWith(
        (_) async => http.Response('tidak boleh dipanggil', 500),
        requested: requests,
      );

      final offline = ItunesTrack.builtInOfflineTracks.first;
      expect(identical(await service.enrichTrack(offline), offline), isTrue);

      final withUrl = ItunesTrack(
        id: 'jamendo-500',
        title: 'Streamed',
        artist: 'Tester',
        query: 'lofi',
        coverColorHex: 0xFF3CB4E7,
        previewUrl: 'https://stream.example/song.mp3',
      );
      expect(identical(await service.enrichTrack(withUrl), withUrl), isTrue);
      expect(requests, isEmpty);
    });

    test('ID bawaan yang belum punya URL diganti data offline bawaan', () async {
      final requests = <Uri>[];
      final service = serviceWith(
        (_) async => http.Response('tidak boleh dipanggil', 500),
        requested: requests,
      );

      final placeholder = ItunesTrack.placeholder(id: 'itn-2');
      final enriched = await service.enrichTrack(placeholder);

      expect(enriched.id, 'itn-2');
      expect(enriched.isOffline, isTrue);
      expect(enriched.title, 'Ombak Laut Lembut');
      expect(requests, isEmpty);
    });

    test('ID Jamendo tanpa previewUrl diambil ulang berdasarkan ID', () async {
      final requests = <Uri>[];
      final service = serviceWith(
        (_) async => okResults([trackJson(id: '303', name: 'Fetched Again')]),
        requested: requests,
      );

      final placeholder = ItunesTrack.placeholder(id: 'jamendo-303');
      final enriched = await service.enrichTrack(placeholder);

      expect(requests, hasLength(1));
      expect(requests.single.queryParameters['id'], '303');
      expect(enriched.id, 'jamendo-303');
      expect(enriched.title, 'Fetched Again');
      expect(enriched.previewUrl, isNotNull);
    });

    test(
      'bila ID Jamendo tidak ditemukan, pakai rekomendasi Jamendo berikutnya',
      () async {
        final requests = <Uri>[];
        final service = serviceWith(
          (request) async {
            if (request.url.queryParameters.containsKey('id')) {
              return okResults(const []);
            }
            return okResults([trackJson(id: '404', name: 'Recommended')]);
          },
          requested: requests,
        );

        final placeholder = ItunesTrack.placeholder(id: 'jamendo-999');
        final enriched = await service.enrichTrack(placeholder);

        expect(requests, hasLength(2));
        expect(requests[0].queryParameters['id'], '999');
        expect(
          requests[1].queryParameters.containsKey('fuzzytags'),
          isTrue,
        );
        expect(requests[1].queryParameters.containsKey('search'), isFalse);
        expect(enriched.id, 'jamendo-404');
        expect(enriched.title, 'Recommended');
      },
    );

    test('saat jaringan gagal total, enrichTrack mengembalikan lagu offline bawaan',
        () async {
      final service = serviceWith(
        (_) async => throw http.ClientException('offline'),
      );

      final placeholder = ItunesTrack.placeholder(id: 'jamendo-999');
      final enriched = await service.enrichTrack(placeholder);

      expect(enriched.isOffline, isTrue);
      expect(enriched.id, ItunesTrack.builtInOfflineTracks.first.id);
    });
  });
}
