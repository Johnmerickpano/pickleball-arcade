import 'package:flutter/material.dart';

import '../game/court_projection.dart';
import '../game/match_config.dart';
import '../game/pickleball_game.dart';
import 'arcade_theme.dart';

/// Shown by the back button (or the pause button): resume or leave.
class PauseOverlay extends StatelessWidget {
  const PauseOverlay({super.key, required this.game, required this.onExit});

  final PickleballGame game;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final role = game.config.role;
    final offline = role == NetRole.offline;
    final note = switch (role) {
      NetRole.offline => null,
      NetRole.host =>
        'Multiplayer: the match keeps running. Leaving ends it for everyone.',
      NetRole.guest =>
        'Multiplayer: the match keeps running while this menu is open.',
    };

    return Container(
      color: const Color(0xB30A0D29),
      alignment: Alignment.center,
      child: Container(
        width: 340,
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
        decoration: BoxDecoration(
          color: Arcade.panel,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Arcade.lime, width: 3),
          boxShadow: const [
            BoxShadow(color: Color(0x66D7F542), blurRadius: 28)
          ],
        ),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.pause_circle_filled_rounded,
                  color: Arcade.lime, size: 40),
              Text('PAUSED',
                  textAlign: TextAlign.center,
                  style: Arcade.label(26, spacing: 4)),
              const SizedBox(height: 4),
              Text(game.referee.scoreCall,
                  textAlign: TextAlign.center,
                  style: Arcade.label(13, color: Arcade.muted)),
              if (note != null) ...[
                const SizedBox(height: 8),
                Text(note,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Arcade.muted, fontSize: 12)),
              ],
              const SizedBox(height: 14),
              ArcadeButton(
                label: 'RESUME',
                icon: Icons.play_arrow_rounded,
                compact: true,
                height: 48,
                onPressed: game.resume,
              ),
              const SizedBox(height: 8),
              Row(children: [
                if (offline) ...[
                  Expanded(
                    child: ArcadeButton(
                      label: 'RESTART',
                      icon: Icons.replay_rounded,
                      color: Arcade.teal,
                      compact: true,
                      height: 44,
                      onPressed: game.restartMatch,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: ValueListenableBuilder<ViewMode>(
                    valueListenable: game.viewMode,
                    builder: (_, mode, __) => ArcadeButton(
                      label: mode.next.label,
                      icon: Icons.switch_video_rounded,
                      color: Arcade.teal,
                      compact: true,
                      height: 44,
                      onPressed: game.toggleView,
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              ArcadeButton(
                label: 'EXIT TO MENU',
                icon: Icons.logout_rounded,
                color: Arcade.coral,
                foreground: Colors.white,
                compact: true,
                height: 44,
                onPressed: onExit,
              ),
            ]),
      ),
    );
  }
}
