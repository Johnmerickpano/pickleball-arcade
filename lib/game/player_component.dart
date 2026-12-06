import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import 'art/character_art.dart';
import 'art/skins.dart';
import 'ball_physics.dart';
import 'court_geometry.dart';
import 'pickleball_game.dart';

class PlayerComponent extends Component with HasGameReference<PickleballGame> {
  PlayerComponent({
    required this.team,
    required this.slot,
    this.isLocalHuman = false,
    Kit? kit,
  }) : kit = kit ?? Kit.forSeat(seatKey(team, slot));

  final Team team;
  final int slot;
  final Kit kit;
  CharacterLook get look => kit.look;
  Color get shirt => look.shirt;

  // Animation state, from how far the feet actually moved (works for remote
  // players driven by network snapshots too).
  double _walkPhase = 0, _moving = 0, _clock = 0;
  double _lastX = double.nan, _lastY = double.nan;
  final bool isLocalHuman;

  /// Feet position on court (feet).
  double x = 0, y = 0;

  /// Desired movement, -1..1 per axis (joystick / AI / remote input).
  final Vector2 moveInput = Vector2.zero();
  double speed = 15; // ft/s
  bool lockedForServe = false;

  double swingTimer = 0;
  static const double swingDuration = 0.28;

  static const double reach = 3.4; // horizontal paddle reach (ft)
  static const double reachHeight = 6.8; // highest contact point (ft)
  static const double footHalfWidth = 0.5; // foot hitbox half-width (ft)

  String get seat => seatKey(team, slot);

  bool get footInKitchen =>
      Court.footInKitchen(team, x, halfWidth: footHalfWidth);

  bool canReach(BallState b) {
    if (Court.sideOf(b.x) != team) return false;
    final dx = b.x - x, dy = b.y - y;
    return dx * dx + dy * dy <= reach * reach && b.z <= reachHeight;
  }

  void swing() => swingTimer = swingDuration;

  void placeAt(double nx, double ny) {
    x = nx;
    y = ny;
    moveInput.setZero();
  }

  /// First person through this player's eyes: their body is the camera.
  bool get _isCamera => isLocalHuman && game.projection.isFirstPerson;

  double get _swingAngle {
    final progress = swingTimer > 0 ? 1 - swingTimer / swingDuration : 0.0;
    final eased = 1 - math.pow(1 - progress, 2).toDouble();
    return swingTimer > 0 ? -0.8 + 3.1 * eased : 0.6;
  }

  @override
  void update(double dt) {
    if (swingTimer > 0) swingTimer = math.max(0.0, swingTimer - dt);
    if (!lockedForServe && moveInput.length2 > 0.0001) {
      final m = moveInput.length > 1 ? moveInput.normalized() : moveInput;
      x += m.x * speed * dt;
      y += m.y * speed * dt;
    }
    // Stay on own side of the net, allow run-off behind baseline / sidelines.
    x = team == Team.a
        ? x.clamp(-8.0, Court.netX - 0.7)
        : x.clamp(Court.netX + 0.7, Court.length + 8);
    y = y.clamp(-4.0, Court.width + 4);
    // The first-person paddle is drawn over everything.
    priority = _isCamera ? 100000 : game.projection.depthPriority(x, y);
    _animate(dt);
  }

  void _animate(double dt) {
    _clock += dt;
    if (_lastX.isNaN || dt <= 0) {
      _lastX = x;
      _lastY = y;
      return;
    }
    final dist =
        math.sqrt((x - _lastX) * (x - _lastX) + (y - _lastY) * (y - _lastY));
    _lastX = x;
    _lastY = y;
    if (dist > 3) return; // teleported to a new rally position
    _walkPhase += dist * 1.6;
    final target = (dist / dt / speed).clamp(0.0, 1.0);
    _moving += (target - _moving) * (1 - math.exp(-dt * 12));
  }

  @override
  void render(Canvas canvas) {
    if (_isCamera) {
      _renderFirstPerson(canvas);
      return;
    }
    final p = game.projection;
    if (!p.visible(x, y) || !p.visible(x, y, 5.6)) return;
    final s = p.scaleAt(x, y);
    final feet = p.project(x, y);

    if (isLocalHuman) {
      // Your player: a lime ring at the feet (orange while touching the
      // kitchen) and a bobbing arrow overhead.
      canvas.drawOval(
          Rect.fromCenter(center: feet, width: 2.3 * s, height: 0.75 * s),
          Paint()
            ..color = footInKitchen
                ? const Color(0xFFFF9F1C)
                : const Color(0xAAD7F542)
            ..style = PaintingStyle.stroke
            ..strokeWidth = footInKitchen ? 3 : 2);
    }

    final view = !p.isFirstPerson
        ? CharacterView.profile
        : (team == p.viewTeam ? CharacterView.back : CharacterView.front);
    paintCharacter(
      canvas,
      feet: feet,
      s: s,
      look: look,
      facing: p.facing(team),
      view: view,
      walkPhase: _walkPhase,
      moving: _moving,
      swingAngle: _swingAngle,
      paddle: kit.paddle,
    );

    if (isLocalHuman) {
      final bobY = math.sin(_clock * 4) * 0.15 * s;
      final tip = feet.translate(0, -6.5 * s + bobY);
      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(tip.dx - 0.38 * s, tip.dy - 0.6 * s)
        ..lineTo(tip.dx + 0.38 * s, tip.dy - 0.6 * s)
        ..close();
      canvas.drawPath(path, Paint()..color = ArtColors.lime);
      canvas.drawPath(
          path,
          Paint()
            ..color = ArtColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
    }
  }

  /// Your own arm and paddle at the bottom of the screen, swinging from the
  /// right across the middle, plus an orange edge glow while your foot is in
  /// the kitchen.
  void _renderFirstPerson(Canvas canvas) {
    final scr = game.projection.screen;
    final u = scr.y / 10; // screen-relative size unit

    if (footInKitchen) {
      final h = scr.y * 0.10;
      canvas.drawRect(
        Rect.fromLTWH(0, scr.y - h, scr.x, h),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00FF9F1C), Color(0xCCFF9F1C)],
          ).createShader(Rect.fromLTWH(0, scr.y - h, scr.x, h)),
      );
    }

    // Swing angle -0.8 (wound back, right) -> 2.3 (followed through, left).
    final a = _swingAngle;
    final t =
        ((a - 0.6) / 1.7).clamp(-1.0, 1.0); // -1 back .. 0 ready .. 1 through
    final shoulder = Offset(scr.x * 0.80, scr.y + u * 1.2);
    final hand = Offset(
        scr.x * (0.66 - 0.16 * t), scr.y - u * (2.4 + 0.6 * (1 - t.abs())));
    final arm = Paint()
      ..color = look.skin
      ..strokeWidth = u * 0.9
      ..strokeCap = StrokeCap.round;
    final sleeve = Paint()
      ..color = shirt
      ..strokeWidth = u * 1.3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(shoulder, Offset.lerp(shoulder, hand, 0.35)!, sleeve);
    canvas.drawLine(Offset.lerp(shoulder, hand, 0.3)!, hand, arm);

    // Wristband, then the paddle pointing up and tilted with the swing.
    canvas.drawCircle(Offset.lerp(shoulder, hand, 0.85)!, u * 0.5,
        Paint()..color = look.accent);
    final tilt = -0.5 * t - 0.25;
    paintPaddle(canvas, hand, Offset(math.sin(tilt), -math.cos(tilt)), u * 2.1,
        face: shirt, skin: kit.paddle);
  }
}
