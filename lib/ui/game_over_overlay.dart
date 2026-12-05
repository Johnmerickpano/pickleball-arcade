import 'package:flutter/material.dart';

import '../game/court_geometry.dart';
import '../game/pickleball_game.dart';
import 'arcade_theme.dart';

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({
    super.key,
    required this.game,
    required this.canRematch,
    required this.onExit,
  });

  final PickleballGame game;
  final bool canRematch;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final ref = game.referee;
    final winner = ref.winner!;
    final youWon = winner == game.config.localTeam;
    final color = winner == Team.a ? Arcade.teal : Arcade.coral;
    final winners =
        game.config.seats.where((s) => parseSeat(s).$1 == winner).toList();

    return Container(
      color: const Color(0xB30A0D29),
      alignment: Alignment.center,
      child: Container(
        width: 460,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
        decoration: BoxDecoration(
          color: Arcade.panel,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color, width: 3),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 30)
          ],
        ),
        child: Row(children: [
          // The winners, paddles up.
          SizedBox(
            width: 140,
            height: 170,
            child: Row(children: [
              for (final s in winners)
                Expanded(
                  child: CharacterPortrait(
                      seat: s,
                      facing: winner == Team.a ? 1 : -1,
                      swing: 2.9,
                      glow: color),
                ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                  youWon
                      ? Icons.emoji_events_rounded
                      : Icons.sports_tennis_rounded,
                  color: youWon ? const Color(0xFFFFD447) : Arcade.muted,
                  size: 40),
              Text(youWon ? 'YOU WIN!' : '${game.config.teamName(winner)} WINS',
                  textAlign: TextAlign.center,
                  style: Arcade.label(26,
                      color: youWon ? Arcade.lime : Colors.white)),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${ref.score[0]}',
                    style: Arcade.label(30, color: Arcade.teal)),
                Text('  –  ', style: Arcade.label(24, color: Arcade.muted)),
                Text('${ref.score[1]}',
                    style: Arcade.label(30, color: Arcade.coral)),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                if (canRematch) ...[
                  Expanded(
                    child: ArcadeButton(
                      label: 'REMATCH',
                      icon: Icons.replay_rounded,
                      compact: true,
                      height: 46,
                      onPressed: game.restartMatch,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: ArcadeButton(
                    label: 'MENU',
                    icon: Icons.home_rounded,
                    color: Arcade.teal,
                    compact: true,
                    height: 46,
                    onPressed: onExit,
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
