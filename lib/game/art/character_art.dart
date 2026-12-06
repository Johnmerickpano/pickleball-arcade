import 'dart:math' as math;
import 'dart:ui';

/// Code-drawn art for players and paddles. Plain dart:ui so both the Flame
/// game and Flutter screens (menu showcase, lobby avatars) can paint it.
///
/// All sizes are in court feet, multiplied by [s] (pixels per foot).

enum HeadGear { cap, headband, visor, ponytail, spiky, bun }

/// Which way the character is seen: from the side (side view), or face-on /
/// from behind (first person).
enum CharacterView { profile, front, back }

class CharacterLook {
  const CharacterLook({
    required this.skin,
    required this.hair,
    required this.shirt,
    required this.accent,
    required this.shorts,
    required this.shoes,
    required this.gear,
  });

  final Color skin, hair, shirt, accent, shorts, shoes;
  final HeadGear gear;
}

abstract final class ArtColors {
  static const teamA = Color(0xFF00C2D1);
  static const teamALight = Color(0xFF7BE7EF);
  static const teamB = Color(0xFFFF5D73);
  static const teamBLight = Color(0xFFFFA8B4);
  static const lime = Color(0xFFD7F542);
  static const ink = Color(0xFF1B1E33);
  static const cream = Color(0xFFFFF6E0);
}

/// Paints a standing player with their feet at [feet].
///
/// [facing] is +1 when they face screen right, -1 for left. [walkPhase]
/// advances with distance run; [moving] (0..1) scales the stride.
/// [swingAngle] is the paddle arm angle, 0 pointing straight down and
/// increasing up toward [facing].
void paintCharacter(
  Canvas canvas, {
  required Offset feet,
  required double s,
  required CharacterLook look,
  double facing = 1,
  CharacterView view = CharacterView.profile,
  double walkPhase = 0,
  double moving = 0,
  double swingAngle = 0.6,
  PaddleSkin? paddle,
  bool shadow = true,
}) {
  final f = facing;
  Offset up(double ft, [double side = 0]) => feet.translate(side * s, -ft * s);
  Paint fill(Color c) => Paint()..color = c;
  Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..strokeWidth = math.max(1.5, w * s)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  final stride = math.sin(walkPhase) * 0.38 * moving;
  final lift = (math.cos(walkPhase).abs()) * 0.18 * moving;
  final bob = lift * 0.4;

  if (shadow) {
    canvas.drawOval(
        Rect.fromCenter(center: feet, width: 1.9 * s, height: 0.55 * s),
        fill(const Color(0x55000000)));
  }

  // Free arm, behind the body, swinging against the stride.
  final freeShoulder = up(4.15 + bob, -f * 0.32);
  final freeHand = up(3.0 + bob, -f * 0.32 - stride * 0.8 * f);
  canvas.drawLine(
      freeShoulder, freeHand, stroke(_shade(look.skin, 0.85), 0.26));

  // Legs and sneakers.
  for (final side in [-1.0, 1.0]) {
    final step = stride * side * f;
    final hip = up(2.3 + bob, side * 0.2);
    final foot = up(0.22 + (side > 0 ? lift : 0), side * 0.18 + step);
    canvas.drawLine(hip, foot, stroke(look.skin, 0.27));
    canvas.drawLine(Offset.lerp(hip, foot, 0.78)!, foot,
        stroke(const Color(0xFFFFFFFF), 0.29));
    final shoe = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: foot.translate(f * 0.14 * s, 0.05 * s),
            width: (view == CharacterView.profile ? 0.72 : 0.5) * s,
            height: 0.3 * s),
        Radius.circular(0.15 * s));
    canvas.drawRRect(shoe, fill(look.shoes));
    canvas.drawLine(
        Offset(shoe.left + 0.05 * s, shoe.bottom),
        Offset(shoe.right - 0.05 * s, shoe.bottom),
        stroke(_shade(look.shoes, 0.7), 0.06));
  }

  // Shorts and shirt.
  canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: up(2.55 + bob), width: 1.25 * s, height: 0.8 * s),
          Radius.circular(0.25 * s)),
      fill(look.shorts));
  final torso =
      Rect.fromCenter(center: up(3.55 + bob), width: 1.3 * s, height: 1.55 * s);
  canvas.drawRRect(RRect.fromRectAndRadius(torso, Radius.circular(0.45 * s)),
      fill(look.shirt));
  // Chest stripe and a soft shade on the back edge.
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(torso, Radius.circular(0.45 * s)));
  canvas.drawRect(
      Rect.fromLTWH(torso.left, torso.top + 0.55 * s, torso.width, 0.22 * s),
      fill(look.accent));
  canvas.drawRect(
      Rect.fromLTWH(f > 0 ? torso.left : torso.right - 0.3 * s, torso.top,
          0.3 * s, torso.height),
      fill(const Color(0x22000000)));
  canvas.restore();

  // Head.
  final hc = up(5.05 + bob);
  final r = 0.68 * s;
  _paintHead(canvas, hc, r, look, f, view);

  // Paddle arm, in front of the body.
  final shoulder = up(4.2 + bob, f * 0.42);
  final dir = Offset(f * math.sin(swingAngle), math.cos(swingAngle));
  final hand = shoulder + dir * (1.05 * s);
  canvas.drawLine(shoulder, hand, stroke(look.skin, 0.27));
  canvas.drawCircle(
      Offset.lerp(shoulder, hand, 0.85)!, 0.15 * s, fill(look.accent));
  paintPaddle(canvas, hand, dir, s, face: look.shirt, skin: paddle);
}

void _paintHead(Canvas canvas, Offset hc, double r, CharacterLook look,
    double f, CharacterView view) {
  Paint fill(Color c) => Paint()..color = c;

  // Ponytail sits behind the head.
  if (look.gear == HeadGear.ponytail && view != CharacterView.front) {
    final tail = hc.translate(
        -f * r * (view == CharacterView.back ? 0 : 1.05), r * 0.05);
    canvas.drawOval(
        Rect.fromCenter(center: tail, width: r * 0.75, height: r * 1.0),
        fill(look.hair));
    canvas.drawCircle(
        hc.translate(-f * r * (view == CharacterView.back ? 0 : 0.8), -r * 0.2),
        r * 0.18,
        fill(look.accent));
  }

  canvas.drawCircle(hc, r, fill(look.skin));

  if (view == CharacterView.back) {
    // Back of the head: hair covers it.
    canvas.drawCircle(hc, r * 1.02, fill(look.hair));
  } else {
    // Hair dome over the top, a bit more at the back in profile.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(
        hc.dx - r * 1.2, hc.dy - r * 1.2, hc.dx + r * 1.2, hc.dy - r * 0.15));
    canvas.drawCircle(hc.translate(0, -r * 0.05), r * 1.06, fill(look.hair));
    canvas.restore();
    if (view == CharacterView.profile) {
      canvas.drawCircle(
          hc.translate(-f * r * 0.45, -r * 0.05), r * 0.62, fill(look.hair));
      canvas.drawCircle(
          hc.translate(f * r * 0.15, r * 0.1), r * 0.62, fill(look.skin));
      canvas.drawCircle(hc.translate(-f * r * 0.05, r * 0.05), r * 0.2,
          fill(_shade(look.skin, 0.88))); // ear
    }

    // Face.
    final ink = fill(ArtColors.ink);
    final blush = fill(const Color(0x55FF6B81));
    final smile = Paint()
      ..color = ArtColors.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.0, r * 0.1);
    if (view == CharacterView.profile) {
      canvas.drawCircle(hc.translate(f * r * 0.55, -r * 0.02), r * 0.12, ink);
      canvas.drawCircle(hc.translate(f * r * 0.5, r * 0.35), r * 0.16, blush);
      canvas.drawArc(
          Rect.fromCenter(
              center: hc.translate(f * r * 0.62, r * 0.3),
              width: r * 0.36,
              height: r * 0.3),
          0.2,
          2.2,
          false,
          smile);
    } else {
      for (final sx in [-1.0, 1.0]) {
        canvas.drawCircle(
            hc.translate(sx * r * 0.33, -r * 0.02), r * 0.12, ink);
        canvas.drawCircle(
            hc.translate(sx * r * 0.55, r * 0.32), r * 0.15, blush);
      }
      canvas.drawArc(
          Rect.fromCenter(
              center: hc.translate(0, r * 0.3),
              width: r * 0.5,
              height: r * 0.35),
          0.3,
          2.5,
          false,
          smile);
    }
  }

  // Headgear.
  switch (look.gear) {
    case HeadGear.cap:
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(
          hc.dx - r * 1.3, hc.dy - r * 1.3, hc.dx + r * 1.3, hc.dy - r * 0.3));
      canvas.drawCircle(hc.translate(0, -r * 0.08), r * 1.08, fill(look.shirt));
      canvas.restore();
      canvas.drawCircle(
          hc.translate(0, -r * 1.08), r * 0.13, fill(look.accent));
      if (view == CharacterView.profile) {
        _brim(canvas, hc, r, f, look.shirt);
      } else if (view == CharacterView.front) {
        canvas.drawOval(
            Rect.fromCenter(
                center: hc.translate(0, -r * 0.32),
                width: r * 1.9,
                height: r * 0.35),
            fill(_shade(look.shirt, 0.8)));
      }
    case HeadGear.visor:
      canvas.drawRect(
          Rect.fromCenter(
              center: hc.translate(0, -r * 0.5),
              width: r * 2.02,
              height: r * 0.28),
          fill(const Color(0xFFFFFFFF)));
      if (view == CharacterView.profile) _brim(canvas, hc, r, f, look.shirt);
      if (view == CharacterView.front) {
        canvas.drawOval(
            Rect.fromCenter(
                center: hc.translate(0, -r * 0.4),
                width: r * 1.9,
                height: r * 0.3),
            fill(look.shirt));
      }
    case HeadGear.headband:
      canvas.save();
      canvas.clipPath(
          Path()..addOval(Rect.fromCircle(center: hc, radius: r * 1.03)));
      canvas.drawRect(
          Rect.fromCenter(
              center: hc.translate(0, -r * 0.48),
              width: r * 2.2,
              height: r * 0.26),
          fill(look.accent));
      canvas.restore();
      if (view != CharacterView.front) {
        canvas.drawLine(
            hc.translate(-f * r * 0.95, -r * 0.45),
            hc.translate(-f * r * 1.4, -r * 0.1),
            Paint()
              ..color = look.accent
              ..strokeWidth = r * 0.18
              ..strokeCap = StrokeCap.round);
      }
    case HeadGear.ponytail:
      break;
    case HeadGear.spiky:
      final spikes = Path();
      for (var i = 0; i < 5; i++) {
        final x = (i - 2) * r * 0.42 - f * r * 0.1;
        final lean = view == CharacterView.profile ? -f * r * 0.25 : 0.0;
        spikes
          ..moveTo(hc.dx + x - r * 0.28, hc.dy - r * 0.55)
          ..lineTo(hc.dx + x + lean, hc.dy - r * (1.45 - (i - 2).abs() * 0.12))
          ..lineTo(hc.dx + x + r * 0.28, hc.dy - r * 0.55)
          ..close();
      }
      canvas.drawPath(spikes, fill(look.hair));
    case HeadGear.bun:
      final bun = hc.translate(
          view == CharacterView.profile ? -f * r * 0.35 : 0, -r * 1.05);
      canvas.drawCircle(bun, r * 0.42, fill(look.hair));
      canvas.drawOval(
          Rect.fromCenter(
              center: bun.translate(0, r * 0.32),
              width: r * 0.6,
              height: r * 0.16),
          fill(look.accent));
  }
}

void _brim(Canvas canvas, Offset hc, double r, double f, Color color) {
  final x0 = hc.dx + f * r * 0.2, x1 = hc.dx + f * r * 1.45;
  canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(math.min(x0, x1), hc.dy - r * 0.42, math.max(x0, x1),
              hc.dy - r * 0.22),
          Radius.circular(r * 0.1)),
      Paint()..color = _shade(color, 0.8));
}

/// Face art printed on a paddle.
enum PaddlePattern { classic, stripes, split, flame, stars, dots, bolt }

/// A paddle design. [face] null means "match the player's shirt".
class PaddleSkin {
  const PaddleSkin({
    required this.id,
    required this.name,
    this.face,
    this.accent = ArtColors.lime,
    this.edge = ArtColors.ink,
    this.pattern = PaddlePattern.classic,
  });

  final String id, name;
  final Color? face;
  final Color accent, edge;
  final PaddlePattern pattern;
}

/// A pickleball paddle held at [grip], pointing along unit vector [dir].
/// [face] is used unless [skin] brings its own colors.
void paintPaddle(Canvas canvas, Offset grip, Offset dir, double s,
    {required Color face, Color edge = ArtColors.ink, PaddleSkin? skin}) {
  final faceColor = skin?.face ?? face;
  final edgeColor = skin?.edge ?? edge;
  final accent = skin?.accent ?? ArtColors.lime;
  final pattern = skin?.pattern ?? PaddlePattern.classic;

  canvas.save();
  canvas.translate(grip.dx, grip.dy);
  canvas.rotate(math.atan2(dir.dy, dir.dx) - math.pi / 2);

  // Handle with grip wrap.
  final handle = RRect.fromRectAndRadius(
      Rect.fromLTRB(-0.1 * s, -0.12 * s, 0.1 * s, 0.5 * s),
      Radius.circular(0.07 * s));
  canvas.drawRRect(handle, Paint()..color = const Color(0xFF2B2D42));
  final wrap = Paint()
    ..color = const Color(0x55FFFFFF)
    ..strokeWidth = math.max(1.0, 0.035 * s);
  for (var i = 0; i < 3; i++) {
    final y = (0.0 + i * 0.13) * s;
    canvas.drawLine(Offset(-0.1 * s, y), Offset(0.1 * s, y + 0.06 * s), wrap);
  }

  // Face, printed art, highlight, edge guard.
  final faceRect = Rect.fromCenter(
      center: Offset(0, 0.98 * s), width: 0.84 * s, height: 1.0 * s);
  final faceR = RRect.fromRectAndRadius(faceRect, Radius.circular(0.38 * s));
  canvas.drawRRect(faceR, Paint()..color = faceColor);
  canvas.save();
  canvas.clipRRect(faceR);
  _paddleArt(canvas, faceRect, s, pattern, accent);
  canvas.restore();
  canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(faceRect.left + 0.12 * s, faceRect.top + 0.1 * s,
              0.22 * s, faceRect.height * 0.55),
          Radius.circular(0.1 * s)),
      Paint()..color = const Color(0x40FFFFFF));
  canvas.drawRRect(
      faceR,
      Paint()
        ..color = edgeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, 0.08 * s));
  canvas.restore();
}

/// Pattern inside the face. In paddle space the handle side is the rect's
/// top (small y) and the tip is its bottom.
void _paddleArt(
    Canvas canvas, Rect r, double s, PaddlePattern pattern, Color accent) {
  final paint = Paint()..color = accent;
  // Normalized point: u -0.5..0.5 across, v 0 (handle side) .. 1 (tip).
  Offset p(double u, double v) =>
      Offset(r.center.dx + u * r.width, r.top + v * r.height);
  Path poly(List<(double, double)> pts) {
    final path = Path()
      ..moveTo(p(pts[0].$1, pts[0].$2).dx, p(pts[0].$1, pts[0].$2).dy);
    for (final (u, v) in pts.skip(1)) {
      final q = p(u, v);
      path.lineTo(q.dx, q.dy);
    }
    return path..close();
  }

  switch (pattern) {
    case PaddlePattern.classic:
      canvas.drawCircle(r.center.translate(0, 0.12 * s), 0.13 * s, paint);
    case PaddlePattern.stripes:
      final band = Paint()
        ..color = accent
        ..strokeWidth = 0.11 * s;
      for (var i = -3; i <= 3; i++) {
        final y = r.center.dy + i * 0.28 * s;
        canvas.drawLine(Offset(r.left - 0.2 * s, y - 0.3 * s),
            Offset(r.right + 0.2 * s, y + 0.3 * s), band);
      }
    case PaddlePattern.split:
      canvas.drawPath(
          poly(const [(-0.6, 0), (0.6, 0), (0.6, 0.35), (-0.6, 0.62)]), paint);
      canvas.drawLine(
          p(-0.6, 0.62),
          p(0.6, 0.35),
          Paint()
            ..color = const Color(0xFFFFFFFF)
            ..strokeWidth = 0.05 * s);
    case PaddlePattern.flame:
      canvas.drawPath(
          poly(const [
            (-0.6, 0),
            (-0.6, 0.4),
            (-0.32, 0.62),
            (-0.26, 0.4),
            (-0.05, 0.85),
            (0.05, 0.5),
            (0.26, 0.72),
            (0.3, 0.42),
            (0.6, 0.58),
            (0.6, 0),
          ]),
          paint);
      canvas.drawPath(
          poly(const [
            (-0.4, 0),
            (-0.38, 0.3),
            (-0.2, 0.45),
            (-0.05, 0.62),
            (0.05, 0.38),
            (0.2, 0.5),
            (0.38, 0.32),
            (0.4, 0),
          ]),
          Paint()..color = const Color(0xFFFFE066));
    case PaddlePattern.stars:
      for (final (u, v, k) in const [
        (-0.18, 0.3, 1.0),
        (0.2, 0.55, 1.3),
        (-0.12, 0.78, 0.8),
        (0.22, 0.2, 0.6),
        (-0.28, 0.55, 0.5),
      ]) {
        final c = p(u, v);
        final a = 0.11 * s * k;
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - a * 2)
              ..lineTo(c.dx + a * 0.45, c.dy - a * 0.45)
              ..lineTo(c.dx + a * 2, c.dy)
              ..lineTo(c.dx + a * 0.45, c.dy + a * 0.45)
              ..lineTo(c.dx, c.dy + a * 2)
              ..lineTo(c.dx - a * 0.45, c.dy + a * 0.45)
              ..lineTo(c.dx - a * 2, c.dy)
              ..lineTo(c.dx - a * 0.45, c.dy - a * 0.45)
              ..close(),
            paint);
      }
    case PaddlePattern.dots:
      for (var iy = 0; iy < 6; iy++) {
        for (var ix = -2; ix <= 2; ix++) {
          final c = Offset(r.center.dx + (ix + (iy.isOdd ? 0.5 : 0)) * 0.22 * s,
              r.top + (iy + 0.5) * 0.19 * s);
          canvas.drawCircle(c, 0.055 * s, paint);
        }
      }
    case PaddlePattern.bolt:
      canvas.drawPath(
          poly(const [
            (0.12, 0.08),
            (-0.22, 0.52),
            (-0.02, 0.52),
            (-0.14, 0.92),
            (0.24, 0.42),
            (0.04, 0.42),
            (0.16, 0.08),
          ]),
          paint);
  }
}

/// A pickleball: lime with its holes, which show once it is big enough.
void paintBall(Canvas canvas, Offset c, double r) {
  canvas.drawCircle(c, r, Paint()..color = ArtColors.lime);
  canvas.drawCircle(c.translate(-r * 0.3, -r * 0.3), r * 0.35,
      Paint()..color = const Color(0x66FFFFFF));
  if (r >= 4.5) {
    final hole = Paint()..color = const Color(0xFF9DB320);
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * math.pi / 5 + 0.4;
      canvas.drawCircle(
          c.translate(math.cos(a) * r * 0.55, math.sin(a) * r * 0.55),
          r * 0.13,
          hole);
    }
    canvas.drawCircle(c, r * 0.13, hole);
  }
  canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0xFF7F9410)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, r * 0.14));
}

Color _shade(Color c, double k) => Color.fromARGB((c.a * 255).round(),
    (c.r * 255 * k).round(), (c.g * 255 * k).round(), (c.b * 255 * k).round());
