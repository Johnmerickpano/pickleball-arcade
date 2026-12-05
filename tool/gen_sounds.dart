// Synthesizes every sound in assets/audio/ (no recorded or licensed audio).
// Run from the project root:  dart run tool/gen_sounds.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const sr = 22050;
final rnd = math.Random(7);

List<double> buf(double secs) => List<double>.filled((secs * sr).round(), 0);

double noise() => rnd.nextDouble() * 2 - 1;

enum Wave { sine, square, triangle, noise }

double osc(Wave w, double phase) => switch (w) {
      Wave.sine => math.sin(2 * math.pi * phase),
      Wave.square => (phase % 1) < 0.5 ? 1.0 : -1.0,
      Wave.triangle => 1 - 4 * ((phase % 1) - 0.5).abs(),
      Wave.noise => noise(),
    };

/// Adds one note: [freq] slides to [freqEnd], exponential decay with time
/// constant [decay] (seconds), short attack, and a fade at the very end.
void tone(
  List<double> b,
  double start,
  double dur,
  double freq, {
  double? freqEnd,
  double amp = 0.3,
  Wave wave = Wave.sine,
  double attack = 0.004,
  double decay = 1e9,
  double vibrato = 0,
  double vibratoRate = 0,
}) {
  final s0 = (start * sr).round();
  final n = (dur * sr).round();
  var phase = 0.0;
  for (var i = 0; i < n && s0 + i < b.length; i++) {
    final t = i / sr;
    final f0 = freqEnd == null ? freq : freq + (freqEnd - freq) * (t / dur);
    final f = f0 * (1 + vibrato * math.sin(2 * math.pi * vibratoRate * t));
    phase += f / sr;
    var env = t < attack ? t / attack : math.exp(-(t - attack) / decay);
    final tail = (n - i) / (0.008 * sr);
    if (tail < 1) env *= tail;
    b[s0 + i] += osc(wave, phase) * amp * env;
  }
}

/// Simple resonant band-pass (RBJ biquad), in place over [from, to).
void bandpass(List<double> b, double f, double q, [int from = 0, int? to]) {
  final w = 2 * math.pi * f / sr, alpha = math.sin(w) / (2 * q);
  final a0 = 1 + alpha;
  final b0 = alpha / a0, b2 = -alpha / a0;
  final a1 = -2 * math.cos(w) / a0, a2 = (1 - alpha) / a0;
  var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  for (var i = from; i < (to ?? b.length); i++) {
    final x = b[i];
    final y = b0 * x + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = x;
    y2 = y1;
    y1 = y;
    b[i] = y;
  }
}

void lowpass(List<double> b, double f) {
  final a = 1 - math.exp(-2 * math.pi * f / sr);
  var y = 0.0;
  for (var i = 0; i < b.length; i++) {
    y += a * (b[i] - y);
    b[i] = y;
  }
}

void mixInto(List<double> dst, List<double> src, double at, [double gain = 1]) {
  final s0 = (at * sr).round();
  for (var i = 0; i < src.length && s0 + i < dst.length; i++) {
    dst[s0 + i] += src[i] * gain;
  }
}

void normalize(List<double> b, double peak) {
  final m = b.fold<double>(0, (a, v) => math.max(a, v.abs()));
  if (m == 0) return;
  for (var i = 0; i < b.length; i++) {
    b[i] = b[i] / m * peak;
  }
}

void writeWav(String name, List<double> b) {
  final data = ByteData(44 + b.length * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + b.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // mono
  data.setUint32(24, sr, Endian.little);
  data.setUint32(28, sr * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, b.length * 2, Endian.little);
  for (var i = 0; i < b.length; i++) {
    data.setInt16(
        44 + i * 2, (b[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  File('assets/audio/$name.wav')
    ..createSync(recursive: true)
    ..writeAsBytesSync(data.buffer.asUint8List());
  stdout.writeln('$name.wav  ${(b.length / sr).toStringAsFixed(2)}s');
}

// ------------------------------------------------------------------ effects

/// The hollow "pock" of a plastic ball off a hard paddle.
List<double> paddle(double pitch) {
  final b = buf(0.14);
  tone(b, 0, 0.14, 1150 * pitch, freqEnd: 820 * pitch, amp: 0.6, decay: 0.022);
  tone(b, 0, 0.14, 1720 * pitch, amp: 0.3, decay: 0.014);
  tone(b, 0, 0.14, 430 * pitch, freqEnd: 300 * pitch, amp: 0.35, decay: 0.03);
  final click = buf(0.012);
  for (var i = 0; i < click.length; i++) {
    click[i] = noise() * (1 - i / click.length);
  }
  bandpass(click, 3000, 0.8);
  mixInto(b, click, 0, 1.4);
  normalize(b, 0.9);
  return b;
}

List<double> bounce() {
  final b = buf(0.12);
  tone(b, 0, 0.12, 240, freqEnd: 110, amp: 0.7, decay: 0.035);
  tone(b, 0, 0.12, 900, freqEnd: 700, amp: 0.15, decay: 0.01);
  normalize(b, 0.8);
  return b;
}

List<double> net() {
  final b = buf(0.3);
  for (var i = 0; i < b.length; i++) {
    final t = i / sr;
    b[i] = noise() * math.exp(-t / 0.08) * (0.6 + 0.4 * math.sin(t * 190));
  }
  bandpass(b, 700, 1.2);
  tone(b, 0, 0.3, 150, freqEnd: 120, amp: 0.25, decay: 0.07);
  normalize(b, 0.75);
  return b;
}

/// Referee whistle for the end of a rally.
List<double> whistle() {
  final b = buf(0.42);
  tone(b, 0, 0.42, 2900,
      amp: 0.5, attack: 0.02, decay: 0.5, vibrato: 0.025, vibratoRate: 34);
  tone(b, 0, 0.42, 5800,
      amp: 0.08, attack: 0.02, decay: 0.5, vibrato: 0.025, vibratoRate: 34);
  final air = buf(0.42);
  for (var i = 0; i < air.length; i++) {
    air[i] = noise() * 0.12;
  }
  bandpass(air, 2900, 3);
  mixInto(b, air, 0);
  normalize(b, 0.55);
  return b;
}

/// Rising chime: your side won the point.
List<double> point() {
  final b = buf(0.6);
  const notes = [1046.5, 1318.5, 1568.0, 2093.0];
  for (var i = 0; i < notes.length; i++) {
    tone(b, i * 0.07, 0.6 - i * 0.07, notes[i],
        wave: Wave.triangle, amp: 0.35, decay: 0.16);
  }
  normalize(b, 0.7);
  return b;
}

/// Crowd: many voices (noise through vowel formants) plus scattered claps.
List<double> crowd(double secs, {double swell = 1}) {
  final b = buf(secs);
  for (var v = 0; v < 24; v++) {
    final voice = buf(secs);
    final start = rnd.nextDouble() * 0.15;
    final rate = 3 + rnd.nextDouble() * 5;
    for (var i = 0; i < voice.length; i++) {
      final t = i / sr;
      if (t < start) continue;
      final env = math.min(1.0, (t - start) / 0.12) *
          math.exp(-(t - start) / (secs * 0.45 * swell));
      voice[i] =
          noise() * env * (0.7 + 0.3 * math.sin(2 * math.pi * rate * t + v));
    }
    bandpass(voice, 350 + rnd.nextDouble() * 700, 6);
    mixInto(b, voice, 0, 0.6);
  }
  final claps = (secs * 26 * swell).round();
  for (var c = 0; c < claps; c++) {
    final clap = buf(0.03);
    for (var i = 0; i < clap.length; i++) {
      clap[i] = noise() * math.exp(-i / (0.006 * sr));
    }
    bandpass(clap, 1400 + rnd.nextDouble() * 900, 1.2);
    final at = rnd.nextDouble() * secs * 0.75;
    final fade = math.exp(-at / (secs * 0.5));
    mixInto(b, clap, at, 0.5 * fade);
  }
  lowpass(b, 5000);
  final fadeN = (0.25 * sr).round();
  for (var i = 0; i < fadeN; i++) {
    b[b.length - 1 - i] *= i / fadeN;
  }
  normalize(b, 0.7);
  return b;
}

List<double> fanfare(bool win) {
  final b = buf(win ? 2.4 : 1.4);
  final notes = win
      ? [(523.3, 0.0), (659.3, 0.12), (784.0, 0.24), (1046.5, 0.4)]
      : [(523.3, 0.0), (466.2, 0.22), (415.3, 0.44), (349.2, 0.66)];
  for (final (f, at) in notes) {
    final long = at == notes.last.$2;
    tone(b, at, long ? 0.9 : 0.2, f,
        wave: Wave.square, amp: 0.13, decay: long ? 0.5 : 0.12);
    tone(b, at, long ? 0.9 : 0.2, f * 2,
        wave: Wave.triangle, amp: 0.12, decay: long ? 0.4 : 0.1);
  }
  if (win) mixInto(b, crowd(2.0, swell: 1.4), 0.35, 0.8);
  normalize(b, 0.8);
  return b;
}

List<double> click() {
  final b = buf(0.05);
  tone(b, 0, 0.05, 1800, freqEnd: 1200, amp: 0.5, decay: 0.012);
  normalize(b, 0.5);
  return b;
}

// ------------------------------------------------------------------ music

/// 8-bar upbeat chiptune loop (C - G - Am - F, twice), 120 bpm.
List<double> menuMusic() {
  const bpm = 120.0;
  const beat = 60 / bpm;
  const bars = 8;
  final b = buf(bars * 4 * beat);
  double hz(int midi) => 440 * math.pow(2, (midi - 69) / 12).toDouble();

  const chords = [
    [48, 52, 55], // C
    [43, 47, 50], // G
    [45, 48, 52], // Am
    [41, 45, 48], // F
  ];
  // Lead line per chord: eighth notes, -1 = rest.
  const leads = [
    [72, 76, 79, 76, 72, -1, 74, 76],
    [74, 79, 83, 79, 74, -1, 76, 74],
    [72, 76, 81, 76, 72, -1, 69, 71],
    [69, 72, 77, 76, 74, -1, 72, 74],
    [79, 76, 79, 84, 79, -1, 76, 79],
    [79, 74, 79, 83, 81, -1, 79, 74],
    [76, 72, 76, 81, 79, -1, 76, 72],
    [77, 76, 74, 72, 74, -1, 72, -1],
  ];

  for (var bar = 0; bar < bars; bar++) {
    final t0 = bar * 4 * beat;
    final chord = chords[bar % 4];
    // Bass: root on every beat, octave on the off-beats.
    for (var q = 0; q < 8; q++) {
      final midi = chord[0] - 12 + (q.isOdd ? 12 : 0);
      tone(b, t0 + q * beat / 2, beat / 2 * 0.9, hz(midi),
          wave: Wave.square, amp: 0.07, decay: 0.15);
    }
    // Pad: soft triangle chord.
    for (final n in chord) {
      tone(b, t0, 4 * beat * 0.97, hz(n + 12),
          wave: Wave.triangle, amp: 0.045, attack: 0.08, decay: 2.5);
    }
    // Lead.
    final lead = leads[bar];
    for (var e = 0; e < 8; e++) {
      if (lead[e] < 0) continue;
      tone(b, t0 + e * beat / 2, beat / 2 * 0.85, hz(lead[e]),
          wave: Wave.square, amp: 0.05, decay: 0.18);
      tone(b, t0 + e * beat / 2, beat / 2 * 0.85, hz(lead[e]),
          wave: Wave.triangle, amp: 0.08, decay: 0.2);
    }
    // Drums: kick on 1 and 3, snare on 2 and 4, hats on eighths.
    for (var q = 0; q < 4; q++) {
      final at = t0 + q * beat;
      if (q.isEven) {
        tone(b, at, 0.16, 150, freqEnd: 45, amp: 0.4, decay: 0.07);
      } else {
        final sn = buf(0.15);
        for (var i = 0; i < sn.length; i++) {
          sn[i] = noise() * math.exp(-i / (0.035 * sr));
        }
        bandpass(sn, 1800, 0.7);
        mixInto(b, sn, at, 0.35);
      }
    }
    for (var e = 0; e < 8; e++) {
      final hat = buf(0.04);
      for (var i = 0; i < hat.length; i++) {
        hat[i] = noise() * math.exp(-i / (0.008 * sr));
      }
      bandpass(hat, 7000, 1);
      mixInto(b, hat, t0 + e * beat / 2, e.isOdd ? 0.12 : 0.07);
    }
  }
  normalize(b, 0.8);
  return b;
}

void main() {
  writeWav('hit', paddle(1));
  writeWav('dink', paddle(0.78));
  writeWav('bounce', bounce());
  writeWav('net', net());
  writeWav('whistle', whistle());
  writeWav('point', point());
  writeWav('cheer', crowd(1.8));
  writeWav('win', fanfare(true));
  writeWav('lose', fanfare(false));
  writeWav('click', click());
  writeWav('menu_music', menuMusic());
}
