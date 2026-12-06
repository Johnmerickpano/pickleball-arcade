import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/art/skins.dart';

/// How big the joystick and action buttons are.
enum ControlSize {
  small(0.85, 'SMALL'),
  normal(1.0, 'NORMAL'),
  large(1.18, 'LARGE');

  const ControlSize(this.scale, this.label);
  final double scale;
  final String label;
}

/// Player preferences, saved on the phone. Works in memory (defaults) until
/// [load] runs, so tests need no plugins.
class AppSettings {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  SharedPreferences? _prefs;

  final sound = ValueNotifier<bool>(true);
  final music = ValueNotifier<bool>(true);
  final vibration = ValueNotifier<bool>(true);
  final leftHanded = ValueNotifier<bool>(false);
  final controlSize = ValueNotifier<ControlSize>(ControlSize.normal);

  /// Chosen in the Locker.
  final characterId = ValueNotifier<String>('ace');
  final paddleId = ValueNotifier<String>('classic');

  Kit get kit =>
      Kit.decode('${characterId.value}.${paddleId.value}', seat: 'a0');

  String _name = 'Player-${1000 + math.Random().nextInt(9000)}';
  bool _seenHowTo = false;

  String get playerName => _name;
  set playerName(String v) {
    _name = v;
    _prefs?.setString('name', v);
  }

  /// False until the player has opened How to Play once.
  bool get seenHowTo => _seenHowTo;
  void markHowToSeen() {
    _seenHowTo = true;
    _prefs?.setBool('seenHowTo', true);
  }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _prefs = p;
      sound.value = p.getBool('sound') ?? true;
      music.value = p.getBool('music') ?? true;
      vibration.value = p.getBool('vibration') ?? true;
      leftHanded.value = p.getBool('leftHanded') ?? false;
      controlSize.value = ControlSize.values.firstWhere(
          (c) => c.name == p.getString('controlSize'),
          orElse: () => ControlSize.normal);
      _seenHowTo = p.getBool('seenHowTo') ?? false;
      characterId.value = p.getString('character') ?? 'ace';
      paddleId.value = p.getString('paddle') ?? 'classic';
      final saved = p.getString('name');
      if (saved == null || saved.trim().isEmpty) {
        p.setString('name', _name); // keep the first random name too
      } else {
        _name = saved;
      }
    } catch (e) {
      debugPrint('Settings not loaded: $e');
    }
    sound.addListener(() => _prefs?.setBool('sound', sound.value));
    music.addListener(() => _prefs?.setBool('music', music.value));
    vibration.addListener(() => _prefs?.setBool('vibration', vibration.value));
    leftHanded
        .addListener(() => _prefs?.setBool('leftHanded', leftHanded.value));
    characterId
        .addListener(() => _prefs?.setString('character', characterId.value));
    paddleId.addListener(() => _prefs?.setString('paddle', paddleId.value));
    controlSize.addListener(
        () => _prefs?.setString('controlSize', controlSize.value.name));
  }
}
