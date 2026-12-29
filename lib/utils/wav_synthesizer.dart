import 'dart:math' as math;
import 'dart:typed_data';

/// Pembangkit PCM WAV 16-bit mono untuk fallback relaksasi offline (BB-09) dan 10 nada alarm.
class WavSynthesizer {
  WavSynthesizer._();

  static const int sampleRate = 22050;

  static Uint8List buildOfflineRelaxationWav() {
    return _encodePcm16Wav(_buildGenericRelaxationSamples());
  }

  /// WAV offline khusus untuk lima lagu bawaan Sleeply. Setiap ID memiliki
  /// karakter suara berbeda agar pratinjau di Web/Android terasa nyata.
  static Uint8List buildOfflineTrackWav(String trackId) {
    switch (trackId) {
      case 'itn-1':
        return _encodePcm16Wav(_buildRainSamples());
      case 'itn-2':
        return _encodePcm16Wav(_buildOceanSamples());
      case 'itn-3':
        return _encodePcm16Wav(_buildForestSamples());
      case 'itn-4':
        return _encodePcm16Wav(_buildLofiSamples());
      case 'itn-5':
        return _encodePcm16Wav(_buildMeditationSamples());
      default:
        return _encodePcm16Wav(_buildGenericRelaxationSamples());
    }
  }

  static Float64List _buildGenericRelaxationSamples() {
    const durationSec = 4.0;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Float64List(sampleCount);
    const freqs = [174.61, 220.0, 261.63, 329.63];

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final env = math.sin(math.pi * (t / durationSec));
      var sum = 0.0;
      for (final f in freqs) {
        sum += math.sin(2 * math.pi * f * t);
      }
      samples[i] = (sum / freqs.length) * 0.25 * env;
    }
    return samples;
  }

  static Float64List _buildRainSamples() {
    const durationSec = 4.0;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Float64List(sampleCount);
    final rng = math.Random(101);
    var filtered = 0.0;

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final noise = rng.nextDouble() * 2 - 1;
      filtered = filtered * 0.94 + noise * 0.06;
      final pad = 0.5 *
          (math.sin(2 * math.pi * 174.61 * t) +
              math.sin(2 * math.pi * 261.63 * t));
      final swell = 0.72 + 0.28 * math.sin(2 * math.pi * 0.25 * t);
      samples[i] = (noise * 0.11 + filtered * 0.48 + pad * 0.11) * swell;
    }
    return samples;
  }

  static Float64List _buildOceanSamples() {
    const durationSec = 4.0;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Float64List(sampleCount);
    final rng = math.Random(202);
    var surf = 0.0;

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final noise = rng.nextDouble() * 2 - 1;
      surf = surf * 0.985 + noise * 0.015;
      final swell = 0.35 +
          0.65 * (0.5 - 0.5 * math.cos(2 * math.pi * 0.25 * t));
      final low = math.sin(2 * math.pi * 110.0 * t) * 0.09;
      samples[i] = (surf * 1.9 + noise * 0.05 + low) * swell;
    }
    return samples;
  }

  static Float64List _buildForestSamples() {
    const durationSec = 4.0;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Float64List(sampleCount);
    final rng = math.Random(303);
    var breeze = 0.0;

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final noise = rng.nextDouble() * 2 - 1;
      breeze = breeze * 0.99 + noise * 0.01;
      final phase = (t * 4.0) % 1.0;
      final gate = phase < 0.45
          ? math.sin(math.pi * (phase / 0.45))
          : 0.0;
      final chirp = math.sin(2 * math.pi * 4200.0 * t) *
          (0.6 + 0.4 * math.sin(2 * math.pi * 38.0 * t));
      final pad = 0.5 *
          (math.sin(2 * math.pi * 130.81 * t) +
              math.sin(2 * math.pi * 196.0 * t));
      samples[i] = chirp * gate * 0.10 + pad * 0.14 + breeze * 0.32;
    }
    return samples;
  }

  static Float64List _buildLofiSamples() {
    const durationSec = 4.0;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Float64List(sampleCount);
    final rng = math.Random(404);
    const kicks = [0.0, 1.0, 2.0, 3.0];
    const snares = [0.5, 1.5, 2.5, 3.5];

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      var value = 0.0;

      for (final k in kicks) {
        if (t >= k && t < k + 0.18) {
          final dt = t - k;
          final freq = 150.0 - 90.0 * (dt / 0.18);
          value += 0.35 * math.sin(2 * math.pi * freq * dt) *
              math.exp(-14 * dt);
        }
      }
      for (final s in snares) {
        if (t >= s && t < s + 0.12) {
          final dt = t - s;
          value += (rng.nextDouble() * 2 - 1) *
              0.12 *
              math.exp(-22 * dt);
        }
      }

      final chord = (math.sin(2 * math.pi * 130.81 * t) +
              0.7 * math.sin(2 * math.pi * 164.81 * t) +
              0.6 * math.sin(2 * math.pi * 196.0 * t) +
              0.5 * math.sin(2 * math.pi * 261.63 * t)) /
          2.8;
      final tremolo = 0.8 + 0.2 * math.sin(2 * math.pi * 2.0 * t);
      samples[i] = value + chord * 0.24 * tremolo;
    }
    return samples;
  }

  static Float64List _buildMeditationSamples() {
    const durationSec = 4.0;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Float64List(sampleCount);
    const freqs = [174.61, 220.0, 261.63, 349.23];

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final swell = 0.75 + 0.25 * math.sin(2 * math.pi * 0.25 * t);
      var sum = 0.0;
      for (var f = 0; f < freqs.length; f++) {
        final freq = freqs[f];
        final beat = 1.0 + 0.0025 * (f + 1);
        sum += math.sin(2 * math.pi * freq * t) +
            0.35 * math.sin(2 * math.pi * freq * 2.0 * t) * beat;
      }
      samples[i] = (sum / freqs.length) * 0.16 * swell;
    }
    return samples;
  }

  static Uint8List buildAlarmToneWav(String synthType) {
    final durationSec = _durationForSynth(synthType);
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Float64List(sampleCount);
    final rng = math.Random(42);

    switch (synthType) {
      case 'emergency-siren':
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          final localT = t % 0.88;
          final phaseProgress = localT / 0.88;
          final freq = phaseProgress < 0.5
              ? 620.0 + (860.0 * (phaseProgress * 2))
              : 1480.0 - (860.0 * ((phaseProgress - 0.5) * 2));
          samples[i] = 0.35 * _softSaw(freq * t);
        }
        break;
      case 'radar-beep':
        const offsets = [0.0, 0.16, 0.32, 0.48, 0.82, 0.98, 1.14];
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          var val = 0.0;
          for (final off in offsets) {
            if (t >= off && t <= off + 0.1) {
              val += 0.32 * math.sin(2 * math.pi * 1046.5 * t) +
                  0.18 * math.sin(2 * math.pi * 2093.0 * t);
            }
          }
          samples[i] = val;
        }
        break;
      case 'school-bell':
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          final mod = (t * 20).floor() % 2 == 0 ? 1.0 : 0.65;
          samples[i] = mod *
              (0.24 * math.sin(2 * math.pi * 1680 * t) +
                  0.14 * math.sin(2 * math.pi * 2540 * t));
        }
        break;
      case 'foghorn-blast':
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          final env = t < 0.14
              ? t / 0.14
              : (t > 1.35 ? math.max(0.0, 1.0 - (t - 1.35) / 0.6) : 1.0);
          samples[i] = env *
              (0.30 * _softSaw(110.0 * t) + 0.22 * _softSaw(164.81 * t));
        }
        break;
      case 'twin-bell-clock':
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          final hit = (t / 0.065).floor();
          final freq = hit % 2 == 0 ? 1840.0 : 2120.0;
          samples[i] = 0.32 * math.sin(2 * math.pi * freq * t) +
              0.15 * math.sin(2 * math.pi * (freq * 1.85) * t);
        }
        break;
      case 'military-bugle':
        const notes = [
          (392.0, 0.0, 0.16),
          (523.25, 0.17, 0.16),
          (659.25, 0.34, 0.12),
          (523.25, 0.47, 0.12),
          (392.0, 0.6, 0.16),
          (659.25, 0.77, 0.24),
          (523.25, 1.03, 0.16),
          (659.25, 1.2, 0.16),
          (523.25, 1.37, 0.16),
          (783.99, 1.54, 0.55),
        ];
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          var val = 0.0;
          for (final n in notes) {
            if (t >= n.$2 && t <= n.$2 + n.$3) {
              val += 0.34 * _softSaw(n.$1 * t);
            }
          }
          samples[i] = val;
        }
        break;
      case 'rooster-crow':
        const syllables = [
          (0.0, 0.14, 640.0, 940.0),
          (0.18, 0.14, 780.0, 1120.0),
          (0.36, 0.18, 920.0, 1320.0),
          (0.58, 1.1, 1420.0, 880.0),
        ];
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          var val = 0.0;
          for (final s in syllables) {
            if (t >= s.$1 && t <= s.$1 + s.$2) {
              final p = (t - s.$1) / s.$2;
              final f = s.$3 + (s.$4 - s.$3) * p;
              val += 0.35 * _softSaw(f * t);
            }
          }
          samples[i] = val;
        }
        break;
      case 'fire-alarm':
        const fireHits = [0.0, 0.55, 1.1];
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          var val = 0.0;
          for (final off in fireHits) {
            if (t >= off && t <= off + 0.4) {
              val += 0.26 * math.sin(2 * math.pi * 3100 * t) +
                  0.24 * math.sin(2 * math.pi * 2920 * t);
            }
          }
          samples[i] = val;
        }
        break;
      case 'temple-gong':
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          final env = math.exp(-1.1 * t);
          final hitNoise = t < 0.08 ? (rng.nextDouble() * 2 - 1) * 0.15 : 0.0;
          samples[i] = env *
                  (0.32 * math.sin(2 * math.pi * 138.59 * t) +
                      0.18 * math.sin(2 * math.pi * 207.65 * t) +
                      0.12 * math.sin(2 * math.pi * 296.0 * t)) +
              hitNoise;
        }
        break;
      default:
        const kicks = [0.0, 0.2, 0.55, 0.75, 1.1];
        const snares = [0.35, 0.9, 1.25, 1.38];
        for (var i = 0; i < sampleCount; i++) {
          final t = i / sampleRate;
          var val = 0.0;
          for (final k in kicks) {
            if (t >= k && t <= k + 0.16) {
              final dt = t - k;
              final f = 160.0 - 110.0 * (dt / 0.16);
              val += 0.42 * math.sin(2 * math.pi * f * dt) * math.exp(-12 * dt);
            }
          }
          for (final s in snares) {
            if (t >= s && t <= s + 0.12) {
              final dt = t - s;
              val += (rng.nextDouble() * 2 - 1) * 0.3 * math.exp(-18 * dt);
            }
          }
          samples[i] = val;
        }
        break;
    }

    return _encodePcm16Wav(samples);
  }

  static double _durationForSynth(String synthType) {
    switch (synthType) {
      case 'radar-beep':
        return 1.45;
      case 'school-bell':
        return 1.65;
      case 'twin-bell-clock':
        return 1.55;
      case 'military-bugle':
        return 2.6;
      case 'rooster-crow':
        return 2.35;
      case 'fire-alarm':
        return 2.2;
      case 'temple-gong':
        return 2.9;
      case 'foghorn-blast':
        return 2.25;
      case 'wake-up-drums':
        return 1.6;
      default:
        return 1.85;
    }
  }

  static double _softSaw(double cycles) {
    final frac = cycles - cycles.floorToDouble();
    return math.sin(2 * math.pi * frac) * 0.7 +
        (2 * frac - 1) * 0.3;
  }

  static Uint8List _encodePcm16Wav(Float64List samples) {
    final dataByteLen = samples.length * 2;
    final buffer = ByteData(44 + dataByteLen);

    void writeAscii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    buffer.setUint32(4, 36 + dataByteLen, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little);
    buffer.setUint16(20, 1, Endian.little);
    buffer.setUint16(22, 1, Endian.little);
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    buffer.setUint32(40, dataByteLen, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      final clamped = samples[i].clamp(-1.0, 1.0);
      buffer.setInt16(44 + i * 2, (clamped * 32767).round(), Endian.little);
    }
    return buffer.buffer.asUint8List();
  }
}
