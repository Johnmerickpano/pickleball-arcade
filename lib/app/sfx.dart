import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'settings.dart';

enum Sound { hit, dink, bounce, net, whistle, point, cheer, win, lose, click }

/// Sound effects, menu music and vibration, all respecting [AppSettings].
/// Every call is fire-and-forget and never throws (no audio in tests).
class Sfx {
  Sfx._();
  static final Sfx instance = Sfx._();

  static const _haptics = MethodChannel('pickleball/haptics');
  static const _music = 'menu_music.wav';

  final _settings = AppSettings.instance;
  final Map<Sound, AudioPool> _pools = {};
  bool _ready = false;
  bool _inGame = false;

  Future<void> init() async {
    try {
      await FlameAudio.audioCache
          .loadAll([for (final s in Sound.values) '${s.name}.wav', _music]);
      // Pools give the rapid in-rally sounds low latency and let them overlap.
      for (final s in [Sound.hit, Sound.dink, Sound.bounce]) {
        _pools[s] = await FlameAudio.createPool('${s.name}.wav', maxPlayers: 3);
      }
      FlameAudio.bgm.initialize(); // pauses music when the app is hidden
      _ready = true;
    } catch (e) {
      debugPrint('Audio unavailable: $e');
    }
    _settings.music.addListener(updateMusic);
    updateMusic();
  }

  void play(Sound s, {double volume = 1}) {
    if (!_ready || !_settings.sound.value) return;
    final v = volume.clamp(0.05, 1.0);
    final pool = _pools[s];
    _quiet(pool != null
        ? pool.start(volume: v)
        : FlameAudio.play('${s.name}.wav', volume: v));
  }

  /// Short vibration. [strength] 1..255.
  void vibrate({int ms = 30, int strength = 160}) {
    if (!_settings.vibration.value) return;
    _quiet(_haptics.invokeMethod('vibrate', {'ms': ms, 'amp': strength}));
  }

  /// A match is on screen: no menu music.
  void enterGame() {
    _inGame = true;
    updateMusic();
  }

  void leaveGame() {
    _inGame = false;
    updateMusic();
  }

  void updateMusic() {
    if (!_ready) return;
    final want = _settings.music.value && !_inGame;
    if (want && !FlameAudio.bgm.isPlaying) {
      _quiet(FlameAudio.bgm.play(_music, volume: 0.4));
    } else if (!want && FlameAudio.bgm.isPlaying) {
      _quiet(FlameAudio.bgm.stop());
    }
  }

  void _quiet(Future<Object?> f) =>
      unawaited(f.then((_) {}, onError: (Object e) => debugPrint('$e')));
}
