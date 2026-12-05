import 'package:flutter/material.dart';

import '../game/court_geometry.dart';
import '../game/pickleball_game.dart';
import 'arcade_theme.dart';

/// Top scoreboard + referee callouts.
class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key, required this.game});
  final PickleballGame game;

  @override
  Widget build(BuildContext context) {
    final ref = game.referee;
    return IgnorePointer(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([ref, game.callout]),
          builder: (context, _) {
            Widget team(Team t, Color color) {
              final serving = ref.servingTeam == t;
              final name = Container(
                constraints: const BoxConstraints(maxWidth: 130),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(8)),
                child: Text(game.config.teamName(t),
                    overflow: TextOverflow.ellipsis,
                    style: Arcade.label(12, color: Arcade.ink, spacing: 0.8)),
              );
              final score = Container(
                width: 46,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF0A0D29),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: serving ? Arcade.lime : const Color(0xFF2A3170),
                      width: 2),
                ),
                child: Text('${ref.scoreOf(t)}',
                    style: Arcade.label(24,
                        color: serving ? Arcade.lime : Colors.white)),
              );
              final ball = AnimatedOpacity(
                opacity: serving ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: Arcade.lime,
                    shape: BoxShape.circle,
                    border: Border.all(color: Arcade.ink, width: 2),
                  ),
                ),
              );
              final parts = [name, const SizedBox(width: 8), score, ball];
              return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: t == Team.a ? parts : parts.reversed.toList());
            }

            return SizedBox(
              width: double.infinity,
              child: Column(children: [
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xE6141A46),
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: const Color(0xFF3A4590), width: 2),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x66000000),
                          blurRadius: 10,
                          offset: Offset(0, 4))
                    ],
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    team(Team.a, Arcade.teal),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        // Who serves, then the call in pickleball order
                        // (server's score first), so "3-5" isn't misread
                        // against the fixed left/right scoreboard.
                        Text('${game.config.teamName(ref.servingTeam)} SERVING',
                            style: Arcade.label(9,
                                color: ref.servingTeam == Team.a
                                    ? Arcade.teal
                                    : Arcade.coral)),
                        Text(ref.scoreCall,
                            style: Arcade.label(13, color: Arcade.cream)),
                        if (ref.doubles)
                          Text('SERVER ${ref.serverNumber}',
                              style: Arcade.label(9, color: Arcade.muted)),
                      ]),
                    ),
                    team(Team.b, Arcade.coral),
                  ]),
                ),
                const SizedBox(height: 8),
                AnimatedSlide(
                  offset: game.callout.value == null
                      ? const Offset(0, -0.4)
                      : Offset.zero,
                  duration: const Duration(milliseconds: 180),
                  child: AnimatedOpacity(
                    opacity: game.callout.value == null ? 0 : 1,
                    duration: const Duration(milliseconds: 180),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: Arcade.lime,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Arcade.ink, width: 2.5),
                        boxShadow: const [
                          BoxShadow(color: Color(0x66D7F542), blurRadius: 14)
                        ],
                      ),
                      child: Text((game.callout.value ?? '').toUpperCase(),
                          style: Arcade.label(13,
                              color: Arcade.ink, spacing: 0.8)),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}
