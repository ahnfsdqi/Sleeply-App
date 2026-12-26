import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../models/itunes_track.dart';
import '../models/wake_alarm_tone.dart';
import '../utils/wav_synthesizer.dart';
import 'itunes_service.dart';

class SleepAudioService extends ChangeNotifier {
  SleepAudioService(this._itunesService);

  final ItunesService _itunesService;
  final AudioPlayer _player = AudioPlayer();

  String? _playingId;
  String? _playingContext;
  String? _loadingContext;
  bool _isOfflineFallback = false;

  Timer? _fadeTimer;
  Timer? _previewStopTimer;
  Timer? _alarmRepeatTimer;
  Timer? _alarmSafetyTimer;

  String? get playingId => _playingId;
  String? get playingContext => _playingContext;
  String? get loadingContext => _loadingContext;
  bool get isOfflineFallback => _isOfflineFallback;

  bool isPlaying(String id, String context) =>
      _playingId == id && _playingContext == context;

  bool isLoading(String context) => _loadingContext == context;

  Future<void> playItunesTrack(
    ItunesTrack track, {
    required String context,
    bool loop = false,
    bool fadeIn = false,
  }) async {
    await stopAll();
    _loadingContext = context;
    _playingId = track.id;
    notifyListeners();

    try {
      final enriched = await _itunesService.enrichTrack(track);
      if (_loadingContext != context) return;

      final url = enriched.previewUrl;
      if (url == null || url.isEmpty) {
        await _startOfflineRelaxationFallback(track.id, context, loop: loop);
        return;
      }

      await _player.setUrl(url).timeout(ItunesService.apiTimeout);
      if (_loadingContext != context) return;

      await _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      await _player.setVolume(fadeIn ? 0.05 : 1.0);

      _loadingContext = null;
      _playingId = enriched.id;
      _playingContext = context;
      _isOfflineFallback = false;
      notifyListeners();

      unawaited(_player.play());
      if (fadeIn) {
        _runFadeIn();
      }
      if (!loop) {
        _previewStopTimer = Timer(const Duration(seconds: 28), () {
          if (_playingContext == context) {
            stopAll();
          }
        });
      }
    } catch (_) {
      if (_loadingContext == context) {
        await _startOfflineRelaxationFallback(track.id, context, loop: loop);
      }
    }
  }

  /// BB-09: Fallback audio relaksasi lokal jika offline, timeout > 3 detik, atau error stream.
  Future<void> _startOfflineRelaxationFallback(
    String trackId,
    String context, {
    required bool loop,
  }) async {
    try {
      final wavBytes = WavSynthesizer.buildOfflineRelaxationWav();
      await _loadWavBytes(wavBytes, fileName: 'sleeply_offline_relax.wav');
      await _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      await _player.setVolume(0.85);

      _loadingContext = null;
      _playingId = trackId;
      _playingContext = context;
      _isOfflineFallback = true;
      notifyListeners();

      unawaited(_player.play());
    } catch (_) {
      _loadingContext = null;
      _playingId = null;
      _playingContext = null;
      _isOfflineFallback = true;
      notifyListeners();
    }
  }

  /// Memutar nada alarm bangun dengan batas pengulangan BB-06 (3x, 5x, atau safety cap 60 mnt).
  Future<void> playWakeAlarm(
    WakeAlarmTone tone, {
    required String context,
    bool loop = false,
    String repeatCount = '3',
    VoidCallback? onAutoStopUnattended,
  }) async {
    await stopAll();
    _loadingContext = context;
    _playingId = tone.id;
    notifyListeners();

    try {
      final wavBytes = WavSynthesizer.buildAlarmToneWav(tone.synthType);
      await _loadWavBytes(wavBytes, fileName: 'sleeply_${tone.id}.wav');
      if (_loadingContext != context) return;

      await _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
      await _player.setVolume(1.0);

      _loadingContext = null;
      _playingId = tone.id;
      _playingContext = context;
      _isOfflineFallback = false;
      notifyListeners();

      unawaited(_player.play());

      if (!loop) {
        _previewStopTimer = Timer(const Duration(seconds: 9), () {
          if (_playingContext == context) {
            stopAll();
          }
        });
      } else {
        _attachAlarmRepeatGuards(
          tone: tone,
          context: context,
          repeatCount: repeatCount,
          onAutoStopUnattended: onAutoStopUnattended,
        );
      }
    } catch (_) {
      _loadingContext = null;
      _playingId = null;
      _playingContext = null;
      notifyListeners();
    }
  }

  void _attachAlarmRepeatGuards({
    required WakeAlarmTone tone,
    required String context,
    required String repeatCount,
    VoidCallback? onAutoStopUnattended,
  }) {
    final maxCycles = repeatCount == '3'
        ? 3
        : (repeatCount == '5' ? 5 : null);

    if (maxCycles != null) {
      var ringCycles = 1;
      _alarmRepeatTimer = Timer.periodic(
        Duration(milliseconds: tone.cycleMs),
        (timer) {
          if (_playingContext != context) {
            timer.cancel();
            return;
          }
          ringCycles++;
          if (ringCycles > maxCycles) {
            timer.cancel();
            stopAll();
            onAutoStopUnattended?.call();
          }
        },
      );
    }

    // Pengaman maksimal 60 menit sesuai aturan BB-06.
    _alarmSafetyTimer = Timer(const Duration(minutes: 60), () {
      if (_playingContext == context) {
        stopAll();
        onAutoStopUnattended?.call();
      }
    });
  }

  Future<void> _loadWavBytes(Uint8List bytes, {required String fileName}) async {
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

  void _runFadeIn() {
    _fadeTimer?.cancel();
    var vol = 0.05;
    _fadeTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      vol = (vol + 0.05).clamp(0.05, 1.0);
      _player.setVolume(vol);
      if (vol >= 1.0) {
        timer.cancel();
      }
    });
  }

  Future<void> stopAll() async {
    _fadeTimer?.cancel();
    _previewStopTimer?.cancel();
    _alarmRepeatTimer?.cancel();
    _alarmSafetyTimer?.cancel();
    _fadeTimer = null;
    _previewStopTimer = null;
    _alarmRepeatTimer = null;
    _alarmSafetyTimer = null;

    _playingId = null;
    _playingContext = null;
    _loadingContext = null;
    _isOfflineFallback = false;

    try {
      await _player.stop();
    } catch (_) {}
    notifyListeners();
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _previewStopTimer?.cancel();
    _alarmRepeatTimer?.cancel();
    _alarmSafetyTimer?.cancel();
    _player.dispose();
    super.dispose();
  }
}
