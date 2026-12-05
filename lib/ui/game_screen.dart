import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../app/sfx.dart';
import '../game/court_geometry.dart';
import '../game/match_config.dart';
import '../game/pickleball_game.dart';
import '../network/app_services.dart';
import '../network/match_link.dart';
import '../network/match_sync.dart';
import 'controls_overlay.dart';
import 'game_over_overlay.dart';
import 'hud_overlay.dart';
import 'pause_overlay.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.config, this.session});

  final MatchConfig config;

  /// Set for multiplayer matches (online or local hotspot).
  final MatchSession? session;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final PickleballGame _game;
  HostMatchSync? _host;
  GuestMatchSync? _guest;
  final _services = AppServices.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Sfx.instance.enterGame();
    _game = PickleballGame(config: widget.config, onMatchFinished: _onFinished);
    final s = widget.session;
    if (s?.host != null) {
      _host = HostMatchSync(link: s!.host!, game: _game)..start();
    } else if (s?.guest != null) {
      _guest =
          GuestMatchSync(link: s!.guest!, game: _game, onHostLost: _hostLost)
            ..start();
    }
  }

  /// Guest: the host left or the connection dropped. Say so, then leave.
  void _hostLost() {
    if (!mounted || _game.overlays.isActive(GameOverlays.gameOver)) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('The host left the match.')),
    );
    Navigator.of(context).pop();
  }

  Future<void> _onFinished(Team winner) async {
    // Only online matches count: CPU and local hotspot games can't farm the
    // leaderboard.
    if (!_services.online || widget.session?.ranked != true) return;
    final uid = _services.auth.uid;
    if (uid == null) return;
    try {
      await _services.leaderboard.recordResult(
        uid: uid,
        name: _services.playerName,
        won: winner == widget.config.localTeam,
      );
    } catch (e) {
      debugPrint('Leaderboard write failed: $e');
    }
  }

  /// Leaving the app (home button, a call) opens the pause menu.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_game.isLoaded) _game.pause();
    }
  }

  /// Back button: open the pause menu; from the menu, back resumes. After the
  /// match is over it just leaves.
  void _onBack() {
    if (!_game.isLoaded || _game.overlays.isActive(GameOverlays.gameOver)) {
      Navigator.of(context).pop();
    } else if (_game.isPaused) {
      _game.resume();
    } else {
      _game.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Sfx.instance.leaveGame();
    _host?.dispose();
    _guest?.dispose();
    widget.session?.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _onBack();
        },
        child: GameWidget<PickleballGame>(
          game: _game,
          initialActiveOverlays: const [
            GameOverlays.hud,
            GameOverlays.controls
          ],
          overlayBuilderMap: {
            GameOverlays.hud: (_, g) => HudOverlay(game: g),
            GameOverlays.controls: (_, g) => ControlsOverlay(game: g),
            GameOverlays.gameOver: (ctx, g) => GameOverOverlay(
                  game: g,
                  canRematch: widget.config.role == NetRole.offline,
                  onExit: () => Navigator.of(ctx).pop(),
                ),
            GameOverlays.pause: (ctx, g) => PauseOverlay(
                  game: g,
                  onExit: () => Navigator.of(ctx).pop(),
                ),
          },
        ),
      ),
    );
  }
}
