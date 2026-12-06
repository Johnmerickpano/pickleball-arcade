import 'dart:ui';

import 'character_art.dart';

/// A playable character: a name and how they look.
class CharacterSkin {
  const CharacterSkin(this.id, this.name, this.look);
  final String id, name;
  final CharacterLook look;
}

/// Everything players can choose from in the Locker.
abstract final class Skins {
  static const characters = [
    CharacterSkin(
        'ace',
        'ACE',
        CharacterLook(
            skin: Color(0xFFF1C27D),
            hair: Color(0xFF4A2C17),
            shirt: ArtColors.teamA,
            accent: ArtColors.cream,
            shorts: Color(0xFF22306B),
            shoes: Color(0xFFFFFFFF),
            gear: HeadGear.cap)),
    CharacterSkin(
        'nova',
        'NOVA',
        CharacterLook(
            skin: Color(0xFFE0AC69),
            hair: Color(0xFFF2C14E),
            shirt: ArtColors.teamB,
            accent: ArtColors.cream,
            shorts: Color(0xFF3A1F4D),
            shoes: Color(0xFFFFFFFF),
            gear: HeadGear.visor)),
    CharacterSkin(
        'kai',
        'KAI',
        CharacterLook(
            skin: Color(0xFFC68642),
            hair: Color(0xFF151515),
            shirt: ArtColors.teamALight,
            accent: Color(0xFF22306B),
            shorts: Color(0xFF22306B),
            shoes: ArtColors.lime,
            gear: HeadGear.headband)),
    CharacterSkin(
        'maya',
        'MAYA',
        CharacterLook(
            skin: Color(0xFF8D5524),
            hair: Color(0xFF151515),
            shirt: ArtColors.teamBLight,
            accent: Color(0xFF3A1F4D),
            shorts: Color(0xFF3A1F4D),
            shoes: Color(0xFFFF9F1C),
            gear: HeadGear.ponytail)),
    CharacterSkin(
        'blaze',
        'BLAZE',
        CharacterLook(
            skin: Color(0xFFF5D0A9),
            hair: Color(0xFFE63946),
            shirt: Color(0xFFFF9F1C),
            accent: Color(0xFF1B1E33),
            shorts: Color(0xFF1B1E33),
            shoes: Color(0xFFE63946),
            gear: HeadGear.spiky)),
    CharacterSkin(
        'luna',
        'LUNA',
        CharacterLook(
            skin: Color(0xFFFFDBAC),
            hair: Color(0xFF6A4C93),
            shirt: Color(0xFFB388EB),
            accent: Color(0xFFFFF6E0),
            shorts: Color(0xFF3D2C6B),
            shoes: Color(0xFFFFFFFF),
            gear: HeadGear.bun)),
    CharacterSkin(
        'rio',
        'RIO',
        CharacterLook(
            skin: Color(0xFF6B3F1F),
            hair: Color(0xFF151515),
            shirt: Color(0xFF2EC27E),
            accent: ArtColors.lime,
            shorts: Color(0xFF0B3D2E),
            shoes: ArtColors.lime,
            gear: HeadGear.spiky)),
    CharacterSkin(
        'zed',
        'ZED',
        CharacterLook(
            skin: Color(0xFFD9A066),
            hair: Color(0xFF3B2A1A),
            shirt: Color(0xFF2B2D42),
            accent: Color(0xFFFFD447),
            shorts: Color(0xFF111111),
            shoes: Color(0xFFFFD447),
            gear: HeadGear.cap)),
  ];

  static const paddles = [
    PaddleSkin(id: 'classic', name: 'CLASSIC'),
    PaddleSkin(
        id: 'volt',
        name: 'VOLT',
        face: Color(0xFF1B1E33),
        accent: ArtColors.lime,
        pattern: PaddlePattern.bolt),
    PaddleSkin(
        id: 'inferno',
        name: 'INFERNO',
        face: Color(0xFF2B1B3D),
        accent: Color(0xFFFF5D2E),
        pattern: PaddlePattern.flame),
    PaddleSkin(
        id: 'galaxy',
        name: 'GALAXY',
        face: Color(0xFF3B1F78),
        accent: Color(0xFFFFF6E0),
        pattern: PaddlePattern.stars),
    PaddleSkin(
        id: 'racer',
        name: 'RACER',
        face: Color(0xFFFFFFFF),
        accent: Color(0xFFE63946),
        pattern: PaddlePattern.stripes),
    PaddleSkin(
        id: 'sunset',
        name: 'SUNSET',
        face: Color(0xFFFF9F1C),
        accent: Color(0xFFFF5D73),
        pattern: PaddlePattern.split),
    PaddleSkin(
        id: 'bubble',
        name: 'BUBBLE',
        face: Color(0xFFFF8FB1),
        accent: Color(0xFFFFFFFF),
        pattern: PaddlePattern.dots),
    PaddleSkin(
        id: 'frost',
        name: 'FROST',
        face: Color(0xFF7BE7EF),
        accent: Color(0xFFFFFFFF),
        edge: Color(0xFF22306B),
        pattern: PaddlePattern.stripes),
  ];

  /// Who the CPU (or an unknown player) is in each seat.
  static const seatDefaults = {
    'a0': 'ace',
    'a1': 'kai',
    'b0': 'nova',
    'b1': 'maya',
  };

  static CharacterSkin? characterById(String? id) =>
      characters.where((c) => c.id == id).firstOrNull;

  static PaddleSkin paddleById(String? id) =>
      paddles.where((p) => p.id == id).firstOrNull ?? paddles.first;
}

/// A character plus a paddle. Sent over the network as "character.paddle";
/// ids this version does not know fall back to defaults.
class Kit {
  const Kit(this.character, this.paddle);
  final CharacterSkin character;
  final PaddleSkin paddle;

  CharacterLook get look => character.look;

  String encode() => '${character.id}.${paddle.id}';

  static Kit forSeat(String seat) => Kit(
      Skins.characterById(Skins.seatDefaults[seat]) ?? Skins.characters.first,
      Skins.paddles.first);

  static Kit decode(String? code, {required String seat}) {
    final parts = (code ?? '').split('.');
    final c = Skins.characterById(parts.first);
    if (c == null) return forSeat(seat);
    return Kit(c, Skins.paddleById(parts.length > 1 ? parts[1] : null));
  }

  /// Kits for every seat: chosen ones from [chosen] (seat -> code), the
  /// rest get seat defaults, skipping characters already taken so nobody on
  /// court looks the same.
  static Map<String, Kit> resolve(
      Iterable<String> seats, Map<String, String> chosen) {
    final out = <String, Kit>{};
    for (final s in seats) {
      if (chosen[s] != null) out[s] = decode(chosen[s], seat: s);
    }
    final taken = out.values.map((k) => k.character.id).toSet();
    for (final s in seats) {
      if (out.containsKey(s)) continue;
      var kit = forSeat(s);
      if (taken.contains(kit.character.id)) {
        final free = Skins.characters.firstWhere((c) => !taken.contains(c.id));
        kit = Kit(free, kit.paddle);
      }
      taken.add(kit.character.id);
      out[s] = kit;
    }
    return out;
  }
}

/// The default look for a seat (CPU players, lobby placeholders).
CharacterLook lookForSeat(String seat) => Kit.forSeat(seat).look;
