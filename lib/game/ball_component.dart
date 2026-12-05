import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../app/sfx.dart';
import 'art/character_art.dart';
import 'ball_physics.dart';
import 'pickleball_game.dart';
import 'shot_planner.dart';

class BallComponent extends Component with HasGameReference<PickleballGame> {
  final BallState state = BallState();

  /// False while held by the server before the serve.
  bool live = false;

  void Function(double x, double y)? onBounce;
  void Function()? onNet;

  final List<(double, double, double)> _trail = [];

  static final _shadow = Paint()..color = const Color(0x55000000);

  void holdAt(double x, double y, double z) {
    state
      ..x = x
      ..y = y
      ..z = z
      ..vx = 0
      ..vy = 0
      ..vz = 0
      ..rolling = false;
    live = false;
    _trail.clear();
  }

  void launch(ShotVelocity v) {
    state
      ..vx = v.vx
      ..vy = v.vy
      ..vz = v.vz
      ..rolling = false;
    live = true;
  }

  /// Ball after a fault: let it die without flying across the screen.
  void deaden() {
    state.vx *= 0.15;
    state.vy *= 0.15;
    if (state.vz > 0) state.vz *= 0.3;
  }

  @override
  void update(double dt) {
    priority = game.projection.depthPriority(state.x, state.y) + 2;
    if (!live) return;
    var remaining = dt;
    while (remaining > 0) {
      final h = math.min(remaining, BallPhysics.maxStep);
      remaining -= h;
      switch (BallPhysics.step(state, h)) {
        case StepEvent.bounce:
          // A ball that only settles into a roll makes no sound.
          if (!state.rolling) {
            Sfx.instance.play(Sound.bounce, volume: 0.35 + state.vz / 14);
          }
          onBounce?.call(state.x, state.y);
          // A ball that dies on its first contact has effectively bounced twice.
          if (state.rolling) onBounce?.call(state.x, state.y);
        case StepEvent.net:
          Sfx.instance.play(Sound.net);
          onNet?.call();
        case StepEvent.none:
          break;
      }
    }
    _trail.add((state.x, state.y, state.z));
    if (_trail.length > 8) _trail.removeAt(0);
  }

  @override
  void render(Canvas canvas) {
    final p = game.projection;
    if (!p.visible(state.x, state.y, state.z)) return;
    final s = p.scaleAt(state.x, state.y);
    final r = (0.32 * s).clamp(3.5, p.screen.y * 0.06);

    final ground = p.project(state.x, state.y);
    final shadowW = r * 2.4 / (1 + state.z * 0.08);
    canvas.drawOval(
        Rect.fromCenter(center: ground, width: shadowW, height: shadowW * 0.35),
        _shadow);

    for (var i = 0; i < _trail.length; i++) {
      final (tx, ty, tz) = _trail[i];
      if (!p.visible(tx, ty, tz)) continue;
      final alpha = (i + 1) / (_trail.length + 1) * 0.35;
      canvas.drawCircle(p.project(tx, ty, tz), r * 0.8,
          Paint()..color = ArtColors.lime.withValues(alpha: alpha));
    }

    paintBall(canvas, p.project(state.x, state.y, state.z), r);
  }
}
