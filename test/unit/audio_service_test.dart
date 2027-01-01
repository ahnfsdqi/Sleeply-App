import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/models/itunes_track.dart';
import 'package:sleeply/models/wake_alarm_tone.dart';
import 'package:sleeply/services/audio_service.dart';
import 'package:sleeply/services/itunes_service.dart';
import 'package:sleeply/services/local_cache_service.dart';

import '../support/fake_just_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  final fakePlatform = FakeJustAudioPlatform();
  late Directory tempDir;
  late LocalCacheService cache;
  late SleepAudioService service;

  setUpAll(() async {
    JustAudioPlatform.instance = fakePlatform;
    tempDir = await Directory.systemTemp.createTemp('sleeply_audio_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getTemporaryDirectory') return tempDir.path;
      return null;
    });
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  setUp(() async {
    fakePlatform.reset();
    SharedPreferences.setMockInitialValues({});
    cache = await LocalCacheService.create();
    final itunes = ItunesService(
      cache,
      client: MockClient((_) async => http.Response('offline', 500)),
    );
    service = SleepAudioService(itunes);
  });

  tearDown(() {
    service.dispose();
  });

  test(
    'Musik tidur offline bawaan diputar sekali (LoopMode.off) lalu berhenti bersih saat selesai',
    () async {
      final track = ItunesTrack.builtInOfflineTracks.first;

      await service.playItunesTrack(track, context: 'sleep', loop: false);
      await pumpEventQueue(times: 30);

      final player = fakePlatform.lastPlayer!;
      expect(service.isPlaying(track.id, 'sleep'), isTrue);
      expect(service.isOfflineFallback, isTrue);
      expect(service.isLoading('sleep'), isFalse);
      expect(player.loadCalls, 1);
      expect(player.loopMode, LoopModeMessage.off);
      expect(player.volumeHistory, contains(0.85));
      expect(player.playCalls, 1);

      final loadedUri = Uri.parse(player.loadedUri!);
      expect(loadedUri.scheme, 'file');
      expect(
        loadedUri.toFilePath().replaceAll('\\', '/'),
        endsWith('sleeply_offline_${track.id}.wav'),
      );
      final wavFile = File.fromUri(loadedUri);
      expect(await wavFile.exists(), isTrue);
      final bytes = await wavFile.readAsBytes();
      expect(bytes.length, greaterThan(44));
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');

      // Setelah satu kali putar selesai: tidak diulang, player dihentikan
      // bersih, dan status selesai ditandai untuk kartu musik Sleep Lock.
      player.emitCompleted();
      await pumpEventQueue(times: 30);
      expect(player.seekHistory, isEmpty);
      expect(player.disposed, isTrue);
      expect(service.isPlaying(track.id, 'sleep'), isFalse);
      expect(service.isCompleted(track.id, 'sleep'), isTrue);
      expect(service.isOfflineFallback, isFalse);

      // Memulai putaran baru menghapus status selesai sebelumnya.
      await service.playItunesTrack(track, context: 'preview', loop: false);
      await pumpEventQueue(times: 30);
      expect(service.isCompleted(track.id, 'sleep'), isFalse);
      expect(service.isCompleted(track.id, 'preview'), isFalse);
      expect(service.isPlaying(track.id, 'preview'), isTrue);

      await service.stopAll();
      await pumpEventQueue(times: 10);
      expect(service.isPlaying(track.id, 'preview'), isFalse);
      expect(service.isOfflineFallback, isFalse);
    },
  );

  test(
    'URL audio tidak aman (http) jatuh ke fallback WAV offline, bukan diputar',
    () async {
      final track = ItunesTrack(
        id: 'jamendo-99',
        title: 'Insecure Stream',
        artist: 'Tester',
        query: 'lofi',
        coverColorHex: 0xFF3CB4E7,
        previewUrl: 'http://insecure.example/audio.mp3',
        durationSeconds: 180,
      );

      await service.playItunesTrack(track, context: 'sleep', loop: false);
      await pumpEventQueue(times: 30);

      final player = fakePlatform.lastPlayer!;
      expect(service.isOfflineFallback, isTrue);
      expect(service.isPlaying(track.id, 'sleep'), isTrue);
      expect(player.loopMode, LoopModeMessage.off);
      final loadedUri = Uri.parse(player.loadedUri!);
      expect(loadedUri.scheme, 'file');
      expect(
        loadedUri.toFilePath().replaceAll('\\', '/'),
        endsWith('sleeply_offline_relax.wav'),
      );
    },
  );

  test(
    'URL streaming HTTPS Jamendo musik tidur diputar sekali dengan LoopMode.off',
    () async {
      final track = ItunesTrack(
        id: 'jamendo-500',
        title: 'Chill Lofi',
        artist: 'Tester',
        query: 'lofi',
        coverColorHex: 0xFF3CB4E7,
        previewUrl: 'https://stream.example/song.mp3',
        durationSeconds: 180,
      );

      await service.playItunesTrack(track, context: 'sleep', loop: false);
      await pumpEventQueue(times: 30);

      final player = fakePlatform.lastPlayer!;
      expect(player.loadedUri, 'https://stream.example/song.mp3');
      expect(player.loopMode, LoopModeMessage.off);
      expect(service.isOfflineFallback, isFalse);
      expect(service.isPlaying(track.id, 'sleep'), isTrue);

      player.emitCompleted();
      await pumpEventQueue(times: 30);
      expect(service.isPlaying(track.id, 'sleep'), isFalse);
      expect(service.isCompleted(track.id, 'sleep'), isTrue);
      expect(player.seekHistory, isEmpty);

      // Pratinjau juga sekali putar (LoopMode.off).
      await service.playItunesTrack(track, context: 'preview', loop: false);
      await pumpEventQueue(times: 30);
      final previewPlayer = fakePlatform.lastPlayer!;
      expect(previewPlayer.loadedUri, 'https://stream.example/song.mp3');
      expect(previewPlayer.loopMode, LoopModeMessage.off);
      expect(service.isPlaying(track.id, 'preview'), isTrue);
    },
  );

  test(
    'Alarm bangun loop berbunyi terus tanpa henti sampai dimatikan eksplisit',
    () async {
      final tone = WakeAlarmTone.defaultTones.first;

      await service.playWakeAlarm(
        tone,
        context: 'wake-alarm',
        loop: true,
      );
      await pumpEventQueue(times: 30);

      final player = fakePlatform.lastPlayer!;
      expect(service.isPlaying(tone.id, 'wake-alarm'), isTrue);
      expect(service.isOfflineFallback, isFalse);
      expect(player.loopMode, LoopModeMessage.one);
      expect(player.volumeHistory, contains(1.0));
      expect(player.playCalls, 1);
      final loadedUri = Uri.parse(player.loadedUri!);
      expect(
        loadedUri.toFilePath().replaceAll('\\', '/'),
        endsWith('sleeply_${tone.id}.wav'),
      );

      // 10 siklus selesai: alarm tidak boleh berhenti sendiri; nada terus
      // diulang sampai pengguna menekan "Matikan Alarm".
      for (var i = 0; i < 10; i++) {
        // Setelah di-seek ke awal, platform melapor ready lalu completed lagi.
        player.emitState(ProcessingStateMessage.ready);
        await pumpEventQueue(times: 10);
        player.emitCompleted();
        await pumpEventQueue(times: 20);
      }
      expect(service.isPlaying(tone.id, 'wake-alarm'), isTrue);
      expect(service.isCompleted(tone.id, 'wake-alarm'), isFalse);
      expect(
        player.seekHistory.where((position) => position == Duration.zero).length,
        10,
      );

      // Hanya perintah eksplisit (tombol Matikan Alarm / stopAll) yang
      // menghentikan alarm.
      await service.stopAll();
      await pumpEventQueue(times: 10);
      expect(service.isPlaying(tone.id, 'wake-alarm'), isFalse);
      expect(service.isCompleted(tone.id, 'wake-alarm'), isFalse);
    },
  );

  test('Pratinjau nada alarm (loop=false) memakai LoopMode.off', () async {
    final tone = WakeAlarmTone.defaultTones[1];

    await service.playWakeAlarm(
      tone,
      context: 'tone-preview',
      loop: false,
    );
    await pumpEventQueue(times: 30);

    final player = fakePlatform.lastPlayer!;
    expect(player.loopMode, LoopModeMessage.off);
    expect(service.isPlaying(tone.id, 'tone-preview'), isTrue);
    expect(player.playCalls, 1);
  });
}
