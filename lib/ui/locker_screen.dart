import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../app/sfx.dart';
import '../game/art/character_art.dart';
import '../game/art/skins.dart';
import 'arcade_theme.dart';
import 'rally_view.dart';

/// Pick your character and paddle. The choice saves immediately and shows
/// in every match, including to other players online and on a hotspot.
class LockerScreen extends StatefulWidget {
  const LockerScreen({super.key});

  @override
  State<LockerScreen> createState() => _LockerScreenState();
}

class _LockerScreenState extends State<LockerScreen> {
  final _settings = AppSettings.instance;
  bool _paddles = false;

  void _pickCharacter(String id) {
    Sfx.instance.play(Sound.click, volume: 0.6);
    setState(() => _settings.characterId.value = id);
  }

  void _pickPaddle(String id) {
    Sfx.instance.play(Sound.dink, volume: 0.7);
    setState(() => _settings.paddleId.value = id);
  }

  @override
  Widget build(BuildContext context) {
    final kit = _settings.kit;
    return Scaffold(
      body: ArcadeBackground(
        child: SafeArea(
          child: Column(children: [
            const ArcadeTopBar(title: 'LOCKER'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(children: [
                  // Live preview: your player practicing.
                  Expanded(
                    flex: 8,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Arcade.panel.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Arcade.lime, width: 2),
                      ),
                      padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                      child: Column(children: [
                        Text(kit.character.name,
                            style: Arcade.label(22, color: Arcade.lime)),
                        Text('${kit.paddle.name} PADDLE',
                            style: Arcade.label(11, color: Arcade.muted)),
                        Expanded(child: RallyView(left: kit)),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 13,
                    child: Column(children: [
                      _Tabs(
                        paddles: _paddles,
                        onChanged: (p) => setState(() => _paddles = p),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _paddles
                            ? _Grid(children: [
                                for (final p in Skins.paddles)
                                  _Card(
                                    label: p.name,
                                    selected: p.id == kit.paddle.id,
                                    onTap: () => _pickPaddle(p.id),
                                    child: CustomPaint(
                                      painter: _PaddlePainter(p, kit.look),
                                      size: Size.infinite,
                                    ),
                                  ),
                              ])
                            : _Grid(children: [
                                for (final c in Skins.characters)
                                  _Card(
                                    label: c.name,
                                    selected: c.id == kit.character.id,
                                    onTap: () => _pickCharacter(c.id),
                                    child: CharacterPortrait(
                                      seat: 'a0',
                                      kit: Kit(c, kit.paddle),
                                      swing: 1.2,
                                    ),
                                  ),
                              ]),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.paddles, required this.onChanged});
  final bool paddles;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, IconData icon, bool on, bool value) => Expanded(
          child: GestureDetector(
            onTap: () => onChanged(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: on ? Arcade.lime : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 16, color: on ? Arcade.ink : Arcade.muted),
                const SizedBox(width: 6),
                Text(label,
                    style: Arcade.label(12,
                        color: on ? Arcade.ink : Arcade.muted, spacing: 1)),
              ]),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xE610153A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Arcade.panelEdge, width: 2),
      ),
      child: Row(children: [
        tab('CHARACTERS', Icons.person_rounded, !paddles, false),
        tab('PADDLES', Icons.sports_tennis_rounded, paddles, true),
      ]),
    );
  }
}

/// 4 x 2 grid that always fits the space (no scrolling).
class _Grid extends StatelessWidget {
  const _Grid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      const cols = 4, rows = 2, gap = 8.0;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      final h = (box.maxHeight - gap * (rows - 1)) / rows;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final c in children) SizedBox(width: w, height: h, child: c),
        ],
      );
    });
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: selected
              ? Arcade.lime.withValues(alpha: 0.14)
              : Arcade.panel.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? Arcade.lime : Arcade.panelEdge,
              width: selected ? 3 : 2),
        ),
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
        child: Stack(children: [
          Column(children: [
            Expanded(child: child),
            Text(label,
                style: Arcade.label(11,
                    color: selected ? Arcade.lime : Colors.white)),
          ]),
          if (selected)
            const Positioned(
              top: 0,
              right: 2,
              child: Icon(Icons.check_circle_rounded,
                  size: 18, color: Arcade.lime),
            ),
        ]),
      ),
    );
  }
}

/// One paddle, upright and large, for the picker.
class _PaddlePainter extends CustomPainter {
  _PaddlePainter(this.skin, this.look);
  final PaddleSkin skin;
  final CharacterLook look;

  @override
  void paint(Canvas canvas, Size size) {
    // The paddle is ~1.6 units long from grip to tip.
    final s = (size.height / 1.75).clamp(0.0, size.width / 1.0);
    final grip = Offset(size.width / 2, size.height - s * 0.12);
    paintPaddle(canvas, grip, const Offset(0, -1), s,
        face: look.shirt, skin: skin);
  }

  @override
  bool shouldRepaint(covariant _PaddlePainter old) =>
      old.skin.id != skin.id || old.look != look;
}
