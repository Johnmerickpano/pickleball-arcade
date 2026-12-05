import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import 'art/character_art.dart';
import 'court_geometry.dart';
import 'pickleball_game.dart';

/// Stadium at dusk: sky, fences with ad boards, run-off, court and lines.
class CourtComponent extends Component with HasGameReference<PickleballGame> {
  CourtComponent() : super(priority: -100000);

  static const _runOff = Color(0xFF2E8B67);
  static const _court = Color(0xFF2361B0);
  static const _kitchen = Color(0xFF3486D6);
  static const _fence = Color(0xFF173D33);

  static final _lines = Paint()
    ..color = const Color(0xFFF7FAFF)
    ..strokeWidth = 2.2
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.square;

  static const _adColors = [
    ArtColors.teamA,
    ArtColors.lime,
    ArtColors.teamB,
    Color(0xFFFF9F1C)
  ];

  @override
  void render(Canvas canvas) {
    final p = game.projection;
    final s = p.screen;

    // Sky.
    final skyBottom = p.isFirstPerson ? p.horizonY : s.y;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, s.x, s.y),
      Paint()
        ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, skyBottom),
            const [Color(0xFF141A46), Color(0xFF4B2C6F), Color(0xFFE0736A)],
            const [0, 0.65, 1]),
    );
    if (p.isFirstPerson) {
      canvas.drawRect(Rect.fromLTWH(0, p.horizonY, s.x, s.y - p.horizonY),
          Paint()..color = const Color(0xFF1E4A3A));
    } else {
      // Ground from the foot of the far fence down to the bottom edge.
      final fenceFoot = p.project(0, -7).dy;
      canvas.drawRect(Rect.fromLTWH(0, fenceFoot, s.x, s.y - fenceFoot),
          Paint()..color = const Color(0xFF1E4A3A));
      _stars(canvas, s, fenceFoot);
    }

    void poly(List<(double, double, double)> pts, Paint paint) {
      final out = p.polygon(pts);
      if (out != null) canvas.drawPath(Path()..addPolygon(out, true), paint);
    }

    void quad(double x0, double y0, double x1, double y1, Color c) => poly(
        [(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0)],
        Paint()..color = c);

    void line(double x0, double y0, double z0, double x1, double y1, double z1,
        Paint paint) {
      final seg = p.segment(x0, y0, z0, x1, y1, z1);
      if (seg != null) canvas.drawLine(seg.$1, seg.$2, paint);
    }

    // Fences. Side view shows only the far one; first person shows the far
    // end and both sides.
    const fx0 = -14.0,
        fx1 = Court.length + 14,
        fy0 = -7.0,
        fy1 = Court.width + 7;
    final walls = <(double, double, double, double)>[(fx0, fy0, fx1, fy0)];
    if (p.isFirstPerson) {
      walls.add((fx0, fy1, fx1, fy1));
      walls.add(
          p.viewTeam == Team.a ? (fx1, fy0, fx1, fy1) : (fx0, fy0, fx0, fy1));
    }
    for (final (ax, ay, bx, by) in walls) {
      _fenceWall(
          canvas, ax, ay, bx, by, p.isFirstPerson ? 9.0 : 3.6, poly, line);
    }

    // Ground between fences, run-off, court, kitchens.
    quad(fx0, fy0, fx1, fy1, const Color(0xFF1E4A3A));
    quad(-9, -4, Court.length + 9, Court.width + 4, _runOff);
    quad(0, 0, Court.length, Court.width, _court);
    final kA = Court.kitchenLineX(Team.a), kB = Court.kitchenLineX(Team.b);
    quad(kA, 0, Court.netX, Court.width, _kitchen);
    quad(Court.netX, 0, kB, Court.width, _kitchen);

    // Lines (baseline -> kitchen line only for the centerlines).
    void ground(double x0, double y0, double x1, double y1) =>
        line(x0, y0, 0, x1, y1, 0, _lines);
    ground(0, 0, Court.length, 0);
    ground(0, Court.width, Court.length, Court.width);
    ground(0, 0, 0, Court.width);
    ground(Court.length, 0, Court.length, Court.width);
    ground(kA, 0, kA, Court.width);
    ground(kB, 0, kB, Court.width);
    ground(0, Court.centerY, kA, Court.centerY);
    ground(kB, Court.centerY, Court.length, Court.centerY);
  }

  /// A chain-link fence [h] ft tall from (ax, ay) to (bx, by) with an ad-board strip
  /// along the bottom and posts every 8 ft.
  void _fenceWall(
    Canvas canvas,
    double ax,
    double ay,
    double bx,
    double by,
    double h,
    void Function(List<(double, double, double)>, Paint) poly,
    void Function(double, double, double, double, double, double, Paint) line,
  ) {
    final board = h * 0.18;
    poly([(ax, ay, 0), (bx, by, 0), (bx, by, h), (ax, ay, h)],
        Paint()..color = _fence.withValues(alpha: 0.92));

    final len = (bx - ax).abs() + (by - ay).abs();
    final n = (len / 8).ceil();
    double lx(double t) => ax + (bx - ax) * t;
    double ly(double t) => ay + (by - ay) * t;

    // Chain-link hint: faint diagonals.
    final mesh = Paint()
      ..color = const Color(0x2EFFFFFF)
      ..strokeWidth = 1;
    final m = (len / 2).ceil();
    for (var i = 0; i < m; i++) {
      final t0 = i / m, t1 = (i + 1) / m;
      line(lx(t0), ly(t0), board, lx(t1), ly(t1), h, mesh);
      line(lx(t1), ly(t1), board, lx(t0), ly(t0), h, mesh);
    }

    // Ad boards in alternating colors.
    for (var i = 0; i < n; i++) {
      final t0 = i / n, t1 = (i + 1) / n;
      poly([
        (lx(t0), ly(t0), 0),
        (lx(t1), ly(t1), 0),
        (lx(t1), ly(t1), board),
        (lx(t0), ly(t0), board)
      ], Paint()..color = _adColors[i % _adColors.length]);
    }

    final post = Paint()
      ..color = const Color(0xFF0D221C)
      ..strokeWidth = 3;
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      line(lx(t), ly(t), 0, lx(t), ly(t), h, post);
    }
    line(
        ax,
        ay,
        h,
        bx,
        by,
        h,
        Paint()
          ..color = const Color(0xFF0D221C)
          ..strokeWidth = 4);
  }

  /// A few fixed stars in the dusk sky above the fence.
  void _stars(Canvas canvas, Vector2 s, double below) {
    final star = Paint()..color = const Color(0x99FFF6E0);
    const pts = [
      (0.08, 0.3),
      (0.22, 0.12),
      (0.37, 0.4),
      (0.55, 0.18),
      (0.68, 0.35),
      (0.83, 0.1),
      (0.94, 0.28)
    ];
    for (final (fx, fy) in pts) {
      final y = fy * below * 0.8;
      canvas.drawCircle(Offset(fx * s.x, y), 1.4, star);
    }
  }
}

class NetComponent extends Component with HasGameReference<PickleballGame> {
  NetComponent() : super(priority: -500);

  @override
  void update(double dt) {
    // Side view: behind everything. First person: sorted by distance, so the
    // far team and a ball beyond the net are drawn behind the mesh.
    final p = game.projection;
    priority = p.isFirstPerson ? p.depthPriority(Court.netX, p.camY) : -500;
  }

  @override
  void render(Canvas canvas) {
    final p = game.projection;
    const x = Court.netX, h = Court.netHeight, top = h + 0.1;
    const y0 = -0.8, y1 = Court.width + 0.8;

    final mesh =
        p.polygon([(x, y0, 0), (x, y1, 0), (x, y1, top), (x, y0, top)]);
    if (mesh == null) return;
    canvas.drawPath(Path()..addPolygon(mesh, true),
        Paint()..color = const Color(0x70101418));

    void seg(double ya, double za, double yb, double zb, Paint paint) {
      final sgm = p.segment(x, ya, za, x, yb, zb);
      if (sgm != null) canvas.drawLine(sgm.$1, sgm.$2, paint);
    }

    // Mesh grid.
    final grid = Paint()
      ..color = const Color(0x40FFFFFF)
      ..strokeWidth = 1;
    for (var y = y0 + 1; y < y1; y += 1) {
      seg(y, 0, y, top, grid);
    }
    for (final z in [0.7, 1.4, 2.1]) {
      seg(y0, z, y1, z, grid);
    }

    // Center strap, tape, posts with caps.
    seg(
        Court.centerY,
        0,
        Court.centerY,
        top,
        Paint()
          ..color = const Color(0xFFF7FAFF)
          ..strokeWidth = 3);
    seg(
        y0,
        top,
        y1,
        top,
        Paint()
          ..color = const Color(0xFFF7FAFF)
          ..strokeWidth = 4);
    final post = Paint()
      ..color = const Color(0xFF22263A)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (final y in [y0, y1]) {
      seg(y, 0, y, top + 0.2, post);
      if (p.visible(x, y, top + 0.2)) {
        canvas.drawCircle(
            p.project(x, y, top + 0.2), 4, Paint()..color = ArtColors.lime);
      }
    }
  }
}
