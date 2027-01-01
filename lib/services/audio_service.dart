import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../models/itunes_track.dart';
import '../models/wake_alarm_tone.dart';
import '../utils/wav_synthesizer.dart';
import 'itunes_service.dart';

class SleepAudioService extends ChangeNotifier {
  SleepAudioService(this._itunesService) {
    _processingStateSub = _player.processingStateStream.listen((state) {
      // Pengaman tambahan: bila platform mengirim status completed pada track
      // yang wajib loop penuh (LoopMode.one / setara ReleaseMode.loop),
      // putar ulang dari awal agar musik tidur tidak pernah berhenti.
      if (state == ProcessingState.completed && _loopCurrent && !_disposed) {
        unawaited(_restartLoop());
      }
    });
  }

  final ItunesService _itunesService;

  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<ProcessingState>? _processingStateSub;

  String? _playingId;
  String? _playingContext;
  String? _loadingContext;

  bool _isOfflineFallback = false;
  bool _loopCurrent = false;
  bool _disposed = false;

  Timer? _fadeTimer;
  Timer? _previewStopTimer;
  Timer? _alarmSafetyTimer;

  int _operationId = 0;

  // ============================================================
  // GETTERS
  // ============================================================

  bool get isOfflineFallback => _isOfflineFallback;

  bool isPlaying(String id, String context) {
    return _playingId == id && _playingContext == context;
  }

  bool isLoading(String context) {
    return _loadingContext == context;
  }

  bool _isCurrentOperation(int operationId) {
    return !_disposed && operationId == _operationId;
  }

  // ============================================================
  // PLAY SLEEP MUSIC - JAMENDO / OFFLINE
  // ============================================================

  Future<void> playItunesTrack(
    ItunesTrack track, {
    required String context,
    bool loop = false,
    bool fadeIn = false,
  }) async {
    await stopAll();

    final operationId = ++_operationId;

    _loadingContext = context;
    _playingId = track.id;
    _playingContext = null;
    _isOfflineFallback = false;

    notifyListeners();

    // Lagu offline bawaan langsung diputar dari WavSynthesizer tanpa
    // menyentuh jaringan, sehingga berfungsi di Web dan Android.
    if (track.isOffline) {
      await _startOfflineRelaxationFallback(
        track.id,
        context,
        loop: loop,
        operationId: operationId,
        fadeIn: fadeIn,
      );
      return;
    }

    try {
      // Mengambil URL streaming melalui Jamendo (atau katalog offline).
      final enriched = await _itunesService.enrichTrack(track);

      if (!_isCurrentOperation(operationId)) return;

      if (enriched.isOffline) {
        await _startOfflineRelaxationFallback(
          enriched.id,
          context,
          loop: loop,
          operationId: operationId,
          fadeIn: fadeIn,
        );
        return;
      }

      // Memastikan URL selalu bertipe String.
      final String audioUrl = (enriched.previewUrl ?? '').trim();

      // Memeriksa ketersediaan URL.
      if (audioUrl.isEmpty) {
        await _startOfflineRelaxationFallback(
          enriched.id,
          context,
          loop: loop,
          operationId: operationId,
          fadeIn: fadeIn,
        );
        return;
      }

      // Memvalidasi URL audio.
      final parsedUrl = Uri.tryParse(audioUrl);

      if (parsedUrl == null ||
          parsedUrl.scheme != 'https' ||
          parsedUrl.host.isEmpty) {
        await _startOfflineRelaxationFallback(
          enriched.id,
          context,
          loop: loop,
          operationId: operationId,
          fadeIn: fadeIn,
        );
        return;
      }

      // Memuat audio penuh dari Jamendo.
      await _player.setUrl(audioUrl).timeout(ItunesService.apiTimeout);

      if (!_isCurrentOperation(operationId)) return;

      // Loop penuh selama Sleep Lock (LoopMode.one setara ReleaseMode.loop).
      await _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      _loopCurrent = loop;

      if (!_isCurrentOperation(operationId)) return;

      // Mengatur volume awal.
      await _player.setVolume(fadeIn ? 0.05 : 0.85);

      if (!_isCurrentOperation(operationId)) return;

      // Memperbarui status pemutaran.
      _loadingContext = null;
      _playingId = enriched.id;
      _playingContext = context;
      _isOfflineFallback = false;

      notifyListeners();

      // Mulai memutar audio.
      unawaited(_player.play());

      if (fadeIn) {
        _runFadeIn(operationId);
      }

      // Tidak ada timer pembatas 28 detik.
      // Audio diputar sampai selesai atau diulang sesuai loop.
    } catch (e) {
      if (!_isCurrentOperation(operationId)) return;

      // Jika API gagal, gunakan suara relaksasi lokal.
      await _startOfflineRelaxationFallback(
        track.id,
        context,
        loop: loop,
        operationId: operationId,
        fadeIn: fadeIn,
      );
    }
  }

  // ============================================================
  // OFFLINE RELAXATION FALLBACK
  // ============================================================

  /// Menggunakan audio relaksasi lokal ketika:
  /// - Lagu offline bawaan Sleeply dipilih.
  /// - Tidak ada koneksi internet.
  /// - Jamendo gagal diakses / diblokir CORS.
  /// - URL audio tidak tersedia.
  /// - Audio gagal dimuat.
  Future<void> _startOfflineRelaxationFallback(
    String trackId,
    String context, {
    required bool loop,
    required int operationId,
    bool fadeIn = false,
  }) async {
    try {
      if (!_isCurrentOperation(operationId)) return;

      final wavBytes = WavSynthesizer.buildOfflineTrackWav(trackId);
      final safeId = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final fileName = trackId.startsWith('itn-')
          ? 'sleeply_offline_$safeId.wav'
          : 'sleeply_offline_relax.wav';

      await _loadWavBytes(wavBytes, fileName: fileName);

      if (!_isCurrentOperation(operationId)) return;

      await _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      _loopCurrent = loop;

      await _player.setVolume(fadeIn ? 0.05 : 0.85);

      if (!_isCurrentOperation(operationId)) return;

      _loadingContext = null;
      _playingId = trackId;
      _playingContext = context;
      _isOfflineFallback = true;

      notifyListeners();

      unawaited(_player.play());

      if (fadeIn) {
        _runFadeIn(operationId);
      }
    } catch (e) {
      if (!_isCurrentOperation(operationId)) return;

      _loadingContext = null;
      _playingId = null;
      _playingContext = null;
      _isOfflineFallback = true;

      notifyListeners();
    }
  }

  // ============================================================
  // WAKE ALARM
  // ============================================================

  /// Memutar nada alarm bangun.
  ///
  /// Saat [loop] aktif, nada berbunyi terus-menerus sampai pengguna mematikan
  /// alarm (atau musik dihentikan lewat [stopAll]); `repeatCount` adalah
  /// jumlah snooze yang dikelola `SleepSessionProvider` (batas
  /// `wakeTarget + repeatCount * snoozeMinutes`), bukan jumlah putar nada.
  /// Pengaman terakhir: alarm berhenti otomatis setelah 60 menit.
  Future<void> playWakeAlarm(
    WakeAlarmTone tone, {
    required String context,
    bool loop = false,
    String repeatCount = '3',
    VoidCallback? onAutoStopUnattended,
  }) async {
    await stopAll();

    final operationId = ++_operationId;

    _loadingContext = context;
    _playingId = tone.id;

    notifyListeners();

    try {
      final wavBytes = WavSynthesizer.buildAlarmToneWav(tone.synthType);

      await _loadWavBytes(wavBytes, fileName: 'sleeply_${tone.id}.wav');

      if (!_isCurrentOperation(operationId)) return;

      await _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      _loopCurrent = loop;

      await _player.setVolume(1.0);

      if (!_isCurrentOperation(operationId)) return;

      _loadingContext = null;
      _playingId = tone.id;
      _playingContext = context;
      _isOfflineFallback = false;

      notifyListeners();

      unawaited(_player.play());

      if (!loop) {
        // Preview nada alarm selama 9 detik.
        // Tidak membatasi durasi musik tidur.
        _previewStopTimer = Timer(const Duration(seconds: 9), () {
          if (_isCurrentOperation(operationId)) {
            unawaited(stopAll());
          }
        });
      } else {
        _attachAlarmRepeatGuards(
          tone: tone,
          context: context,
          repeatCount: repeatCount,
          operationId: operationId,
          onAutoStopUnattended: onAutoStopUnattended,
        );
      }
    } catch (e) {
      if (!_isCurrentOperation(operationId)) return;

      _loopCurrent = false;
      _loadingContext = null;
      _playingId = null;
      _playingContext = null;

      notifyListeners();
    }
  }

  /// Mengulang track aktif dari awal bila platform berhenti di akhir lagu.
  Future<void> _restartLoop() async {
    if (_disposed || !_loopCurrent) return;
    try {
      await _player.seek(Duration.zero);
      if (_disposed || !_loopCurrent) return;
      unawaited(_player.play());
    } catch (_) {
      // Abaikan; pemutaran berikutnya akan mencoba lagi.
    }
  }

  // ============================================================
  // ALARM REPEAT GUARDS
  // ============================================================

  void _attachAlarmRepeatGuards({
    required WakeAlarmTone tone,
    required String context,
    required String repeatCount,
    required int operationId,
    VoidCallback? onAutoStopUnattended,
  }) {
    // Alarm yang sedang berbunyi TIDAK boleh berhenti sendiri setelah
    // beberapa siklus nada: pengguna harus mematikannya (atau menjeda lewat
    // snooze). Batas repeat/snooze dihitung oleh SleepSessionProvider.
    // `tone` dan `repeatCount` dipertahankan untuk kompatibilitas signature.
    assert(tone.cycleMs > 0);
    debugPrint(
      'SleepAudioService: alarm loop aktif (repeatCount=$repeatCount), '
      'berbunyi sampai dimatikan atau safety cap 60 menit.',
    );

    // Pengaman terakhir: hentikan alarm tanpa disentuh setelah 60 menit.
    _alarmSafetyTimer = Timer(const Duration(minutes: 60), () {
      if (_isCurrentOperation(operationId) && _playingContext == context) {
        unawaited(stopAll());

        onAutoStopUnattended?.call();
      }
    });
  }

  // ============================================================
  // LOAD WAV AUDIO
  // ============================================================

  Future<void> _loadWavBytes(
    Uint8List bytes, {
    required String fileName,
  }) async {
    if (kIsWeb) {
      final uri = Uri.dataFromBytes(bytes, mimeType: 'audio/wav');

      await _player.setAudioSource(AudioSource.uri(uri));

      return;
    }

    final dir = await getTemporaryDirectory();

    final file = File('${dir.path}${Platform.pathSeparator}$fileName');

    await file.writeAsBytes(bytes, flush: true);

    await _player.setFilePath(file.path);
  }

  // ============================================================
  // FADE IN
  // ============================================================

  void _runFadeIn(int operationId) {
    _fadeTimer?.cancel();

    var volume = 0.05;

    _fadeTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!_isCurrentOperation(operationId)) {
        timer.cancel();
        return;
      }

      volume = (volume + 0.05).clamp(0.05, 0.85);

      unawaited(_player.setVolume(volume));

      if (volume >= 0.85) {
        timer.cancel();
        _fadeTimer = null;
      }
    });
  }

  // ============================================================
  // STOP ALL AUDIO
  // ============================================================

  Future<void> stopAll() async {
    // Membatalkan proses pemutaran yang masih berlangsung.
    _operationId++;
    _loopCurrent = false;

    // Menghentikan semua timer.
    _fadeTimer?.cancel();
    _previewStopTimer?.cancel();
    _alarmSafetyTimer?.cancel();

    _fadeTimer = null;
    _previewStopTimer = null;
    _alarmSafetyTimer = null;

    // Reset status pemutaran.
    _playingId = null;
    _playingContext = null;
    _loadingContext = null;
    _isOfflineFallback = false;

    try {
      await _player.stop();
    } catch (_) {
      // Mengabaikan error ketika player sudah berhenti.
    }

    if (!_disposed) {
      notifyListeners();
    }
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _disposed = true;
    _loopCurrent = false;

    _operationId++;

    _fadeTimer?.cancel();
    _previewStopTimer?.cancel();
    _alarmSafetyTimer?.cancel();

    _fadeTimer = null;
    _previewStopTimer = null;
    _alarmSafetyTimer = null;

    unawaited(_processingStateSub?.cancel());
    unawaited(_player.dispose());

    super.dispose();
  }
}
