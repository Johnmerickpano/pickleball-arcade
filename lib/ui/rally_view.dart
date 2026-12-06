import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game/art/character_art.dart';
import '../game/art/skins.dart';
import 'arcade_theme.dart';

/// Two players rallying across a little net, forever: they shuffle in, wind
/// up and swing as the ball arrives. With no [right] player, [left] practices
/// alone against balls coming in from the right.
class RallyView extends StatefulWidget {
  const RallyView({super.key, required this.left, this.right});
  final Kit left;
  final Kit? right;

  @override
  State<RallyView> createState() => _RallyViewState();
}

class _RallyViewState extends State<RallyView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(
      painter: _RallyPainter(_c, widget.left, widget.right),
      size: Size.infinite,
    );
    // Solo practice: balls come from off to the side, so keep them inside
    // the preview box.
    return RepaintBoundary(
        child: widget.right == null ? ClipRect(child: paint) : paint);
  }
}

class _RallyPainter extends CustomPainter {
  _RallyPainter(this.anim, this.left, this.right) : super(repaint: anim);
  final Animation<double> anim;
  final Kit left;
  final Kit? right;

  static double _ease(double k) => 1 - (1 - k) * (1 - k);
  static double _smooth(double k) => k * k * (3 - 2 * k);

  /// Paddle arm angle around this player's hit (rel in cycles, 0 = contact).
  static double _swing(double rel) {
    double seg(double a, double b) => ((rel - a) / (b - a)).clamp(0.0, 1.0);
    if (rel >= -0.16 && rel < -0.03) {
      return 0.6 + (-0.6 - 0.6) * _smooth(seg(-0.16, -0.03));
    }
    if (rel >= -0.03 && rel < 0.06) {
      return -0.6 + 2.9 * _ease(seg(-0.03, 0.06));
    }
    if (rel >= 0.06 && rel < 0.32) {
      return 2.3 + (0.6 - 2.3) * _smooth(seg(0.06, 0.32));
    }
    return 0.6;
  }

  /// A step toward the ball just before hitting, 0..1.
  static double _step(double rel) {
    if (rel < -0.3 || rel > 0.12) return 0;
    return math.sin(math.pi * (rel + 0.3) / 0.42);
  }

  static double _wrap(double v) => v - (v + 0.5).floorToDouble();

  /// Where the paddle face is at contact for a player at [feet].
  static Offset _contact(Offset feet, double f, double s, double stepX) {
    const a = 1.0; // swing angle at contact
    final shoulder = feet.translate(stepX + f * 0.42 * s, -4.2 * s);
    return shoulder +
        Offset(f * math.sin(a), math.cos(a)) * ((1.05 + 0.98) * s);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final solo = right == null;
    final c = anim.value;
    final s = math.min(size.height / 7.4, size.width / (solo ? 6.5 : 10.5));
    final ground = size.height - s * 0.55;
    final cx = size.width / 2;
    final lx = solo ? cx - 1.2 * s : cx - 3.7 * s;
    final rx = cx + 3.7 * s;

    // Spotlights.
    void spot(double x, Color color) => canvas.drawOval(
        Rect.fromCenter(
            center: Offset(x, ground), width: s * 3.4, height: s * 0.9),
        Paint()
          ..shader = ui.Gradient.radial(Offset(x, ground), s * 1.7,
              [color.withValues(alpha: 0.7), color.withValues(alpha: 0)]));
    spot(lx, Arcade.teal);
    if (!solo) spot(rx, Arcade.coral);

    // Net in the middle (rally only).
    if (!solo) {
      final top = ground - 2.4 * s;
      final post = Paint()
        ..color = const Color(0xFFB8C0E8)
        ..strokeWidth = math.max(2, 0.12 * s);
      canvas.drawLine(Offset(cx, ground), Offset(cx, top), post);
      final mesh = Paint()
        ..color = const Color(0x55FFFFFF)
        ..strokeWidth = 1;
      for (var i = 1; i < 6; i++) {
        final y = top + (ground - top) * i / 6;
        canvas.drawLine(
            Offset(cx - 0.12 * s, y), Offset(cx + 0.12 * s, y), mesh);
      }
      canvas.drawLine(
          Offset(cx - 0.18 * s, top),
          Offset(cx + 0.18 * s, top),
          Paint()
            ..color = Arcade.cream
            ..strokeWidth = math.max(3, 0.2 * s)
            ..strokeCap = StrokeCap.round);
    }

    // Players: left hits at c = 0, right at c = 0.5.
    final relL = _wrap(c);
    final relR = _wrap(c - 0.5);
    final stepL = _step(relL) * 0.35 * s;
    final stepR = -_step(relR) * 0.35 * s;
    final feetL = Offset(lx, ground);
    final feetR = Offset(rx, ground);

    void player(Kit kit, Offset feet, double f, double rel, double stepX) {
      final step = _step(rel);
      paintCharacter(canvas,
          feet: feet.translate(stepX, 0),
          s: s,
          look: kit.look,
          facing: f,
          walkPhase: (rel + 0.3) * math.pi * 4,
          moving: step * 0.8,
          swingAngle: _swing(rel),
          paddle: kit.paddle);
    }

    player(left, feetL, 1, relL, stepL);
    final r = right;
    if (r != null) player(r, feetR, -1, relR, stepR);

    // Ball.
    final hitL = _contact(feetL, 1, s, 0.35 * s * _step(0));
    final Offset hitR = r != null
        ? _contact(feetR, -1, s, -0.35 * s * _step(0))
        : Offset(size.width + s, ground - 5.5 * s);
    Offset ballAt(double cc) {
      final going = cc < 0.5; // left -> right
      final u = (going ? cc : cc - 0.5) / 0.5;
      final a = going ? hitL : hitR;
      final b = going ? hitR : hitL;
      final lift = (solo ? 1.2 : 2.4) * s * 4 * u * (1 - u);
      return Offset.lerp(a, b, u)!.translate(0, -lift);
    }

    final ball = ballAt(c);
    final br = 0.36 * s;
    final shadowW =
        br * 2.4 * (1 - ((ground - ball.dy) / (8 * s)).clamp(0, 0.6));
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(ball.dx, ground),
            width: shadowW,
            height: shadowW * 0.3),
        Paint()..color = const Color(0x55000000));
    for (var i = 4; i >= 1; i--) {
      final p = ballAt((c - i * 0.012) % 1.0);
      if ((p - ball).distance > 3 * s) continue; // don't trail across a hit
      canvas.drawCircle(p, br * 0.8,
          Paint()..color = Arcade.lime.withValues(alpha: 0.08 * (5 - i)));
    }
    paintBall(canvas, ball, br);
  }

  @override
  bool shouldRepaint(covariant _RallyPainter old) =>
      old.left.encode() != left.encode() ||
      old.right?.encode() != right?.encode();
}
