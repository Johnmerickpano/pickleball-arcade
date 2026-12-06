import 'package:flutter_test/flutter_test.dart';
import 'package:pickleball_arcade/game/art/skins.dart';

void main() {
  test('a kit round-trips through its network code', () {
    final kit = Kit(Skins.characterById('blaze')!, Skins.paddleById('inferno'));
    final back = Kit.decode(kit.encode(), seat: 'a0');
    expect(back.character.id, 'blaze');
    expect(back.paddle.id, 'inferno');
  });

  test('unknown or missing codes fall back to the seat default', () {
    expect(Kit.decode(null, seat: 'b0').character.id, 'nova');
    expect(Kit.decode('robot.laser', seat: 'a1').character.id, 'kai');
    expect(Kit.decode('luna.laser', seat: 'a0').paddle.id, 'classic');
  });

  test('CPU players never copy a chosen character', () {
    final kits = Kit.resolve(const ['a0', 'a1', 'b0', 'b1'],
        {'a0': 'nova.galaxy', 'b1': 'kai.volt'});
    expect(kits['a0']!.character.id, 'nova');
    expect(kits['b1']!.character.id, 'kai');
    final ids = kits.values.map((k) => k.character.id).toList();
    expect(ids.toSet().length, 4, reason: 'all four look different: $ids');
  });

  test('every catalog id is unique', () {
    final c = Skins.characters.map((x) => x.id).toList();
    final p = Skins.paddles.map((x) => x.id).toList();
    expect(c.toSet().length, c.length);
    expect(p.toSet().length, p.length);
  });
}
