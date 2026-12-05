import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/settings.dart';
import 'arcade_theme.dart';

/// Five swipeable cards: controls, serving, the two-bounce rule, the
/// kitchen, and scoring. Each pairs a small diagram with a few short lines.
class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({super.key});

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _Page {
  const _Page(this.title, this.color, this.diagram, this.lines);
  final String title;
  final Color color;
  final _Diagram diagram;
  final List<String> lines;
}

enum _Diagram { controls, serve, twoBounce, kitchen, scoring }

const _pages = [
  _Page('CONTROLS', Arcade.lime, _Diagram.controls, [
    'Joystick: run around your side of the court.',
    'SWING: hold to charge, let go to hit. A longer hold hits harder.',
    'DINK: a soft shot that drops just over the net.',
    'Push the joystick up or down while you hit to aim at a sideline.',
    'VIEW (top right) switches between side view and first person.',
  ]),
  _Page('SERVING', Arcade.teal, _Diagram.serve, [
    'Serve from behind your baseline: hold SWING, then let go.',
    'The ball must land in the box diagonally across the net.',
    'It must fly past the kitchen. A serve into the kitchen is a fault.',
    'Each time the serving side wins a point, the server switches sides.',
  ]),
  _Page('TWO-BOUNCE RULE', Arcade.orange, _Diagram.twoBounce, [
    'The return of serve must bounce before it is hit.',
    'The serving side\'s next shot must bounce too.',
    'After those two bounces, anyone may volley (hit it in the air).',
    'Hitting it in the air too early is a fault.',
  ]),
  _Page('THE KITCHEN', Arcade.coral, _Diagram.kitchen, [
    'The kitchen is the zone right next to the net on both sides.',
    'You can never volley while standing in it.',
    'Your ring turns ORANGE when you are in the kitchen.',
    'You may step in to hit a ball that has already bounced.',
  ]),
  _Page('SCORING', Color(0xFFFFD447), _Diagram.scoring, [
    'Only the serving side scores a point.',
    'If the receivers win the rally: SIDE OUT, and they serve next.',
    'First to 11 wins, but you must lead by 2.',
    'Doubles: each player on a team serves before a side out. The call is '
        'server score - receiver score - server number, e.g. 4-2-1.',
    'Doubles starts at 0-0-2, so the first team gets only one server.',
  ]),
];

class _HowToPlayScreenState extends State<HowToPlayScreen> {
  final _pager = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    AppSettings.instance.markHowToSeen();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _go(int i) => _pager.animateToPage(i,
      duration: const Duration(milliseconds: 260), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: ArcadeBackground(
        child: SafeArea(
          child: Column(children: [
            ArcadeTopBar(
              title: 'HOW TO PLAY',
              trailing: Text('${_page + 1} / ${_pages.length}',
                  style: Arcade.label(14, color: Arcade.muted)),
            ),
            Expanded(
              child: PageView(
                controller: _pager,
                onPageChanged: (i) => setState(() => _page = i),
                children: [for (final p in _pages) _PageView(page: p)],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(children: [
                SizedBox(
                  width: 130,
                  child: _page == 0
                      ? null
                      : ArcadeButton(
                          label: 'BACK',
                          icon: Icons.chevron_left_rounded,
                          color: Arcade.panelEdge,
                          compact: true,
                          height: 40,
                          onPressed: () => _go(_page - 1),
                        ),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        GestureDetector(
                          onTap: () => _go(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _page ? 22 : 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: i == _page
                                  ? _pages[i].color
                                  : Arcade.panelEdge,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 130,
                  child: ArcadeButton(
                    label: last ? 'GOT IT' : 'NEXT',
                    icon: last
                        ? Icons.check_rounded
                        : Icons.chevron_right_rounded,
                    compact: true,
                    height: 40,
                    onPressed: last
                        ? () => Navigator.of(context).pop()
                        : () => _go(_page + 1),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _PageView extends StatelessWidget {
  const _PageView({required this.page});
  final _Page page;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: Row(children: [
        Expanded(
          flex: 10,
          child: Container(
            decoration: BoxDecoration(
              color: Arcade.panel.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: page.color, width: 2),
            ),
            padding: const EdgeInsets.all(14),
            child: CustomPaint(
              painter: _DiagramPainter(page.diagram, page.color),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          flex: 11,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(page.title, style: Arcade.label(22, color: page.color)),
              const SizedBox(height: 10),
              for (final line in page.lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6, right: 9),
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                              color: page.color, shape: BoxShape.circle),
                        ),
                      ),
                      Expanded(
                        child: Text(line,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                height: 1.3)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

/// Top-down court sketches (net vertical in the middle) and a controls map.
class _DiagramPainter extends CustomPainter {
  _DiagramPainter(this.kind, this.accent);
  final _Diagram kind;
  final Color accent;

  static const _court = Color(0xFF2E7D6B);
  static const _line = Colors.white;

  @override
  void paint(Canvas canvas, Size size) {
    if (kind == _Diagram.controls) return _controls(canvas, size);

    // Court 44 x 20, fit with margins.
    final s = math.min(size.width / 48, size.height / 24);
    final w = 44 * s, h = 20 * s;
    final o = Offset((size.width - w) / 2, (size.height - h) / 2);
    Offset at(double x, double y) => o + Offset(x * s, y * s);
    final k = 7.0; // kitchen depth

    canvas.drawRect(o & Size(w, h), Paint()..color = _court);
    if (kind == _Diagram.kitchen) {
      final glow = Paint()..color = Arcade.orange.withValues(alpha: 0.55);
      canvas.drawRect(Rect.fromPoints(at(22 - k, 0), at(22 + k, 20)), glow);
      _text(canvas, 'KITCHEN', at(22 - k / 2, 10), 11, Arcade.ink);
      _text(canvas, 'KITCHEN', at(22 + k / 2, 10), 11, Arcade.ink);
    }
    if (kind == _Diagram.serve) {
      canvas.drawRect(Rect.fromPoints(at(22 + k, 0), at(44, 10)),
          Paint()..color = accent.withValues(alpha: 0.45));
    }

    final line = Paint()
      ..color = _line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(o & Size(w, h), line);
    canvas.drawLine(at(22 - k, 0), at(22 - k, 20), line);
    canvas.drawLine(at(22 + k, 0), at(22 + k, 20), line);
    canvas.drawLine(at(0, 10), at(22 - k, 10), line);
    canvas.drawLine(at(22 + k, 10), at(44, 10), line);
    // Net.
    canvas.drawLine(
        at(22, -1),
        at(22, 21),
        Paint()
          ..color = Arcade.cream
          ..strokeWidth = 4);

    switch (kind) {
      case _Diagram.serve:
        _player(canvas, at(-0.8, 15), Arcade.teal, 'YOU');
        _arrow(canvas, at(0.5, 15), at(36, 5), accent);
        _text(canvas, 'TARGET BOX', at(36, 2.2), 11, Colors.white);
      case _Diagram.twoBounce:
        _player(canvas, at(-0.8, 15), Arcade.teal, null);
        _player(canvas, at(44.8, 5), Arcade.coral, null);
        _arrow(canvas, at(0.5, 15), at(35, 6), Arcade.teal);
        _bounce(canvas, at(35, 6), '1');
        _arrow(canvas, at(43, 5), at(8, 13), Arcade.coral);
        _bounce(canvas, at(8, 13), '2');
        _text(canvas, 'then volleys are OK', at(22, 22.6), 11, accent);
      case _Diagram.kitchen:
        _player(canvas, at(18, 14), Arcade.teal, null, ring: Arcade.orange);
        _text(canvas, 'NO VOLLEY HERE', at(22, 22.6), 11, Arcade.orange);
      case _Diagram.scoring:
        _scoreboard(canvas, size);
      case _Diagram.controls:
        break;
    }
  }

  void _controls(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) * 0.2;
    final stick = Offset(size.width * 0.24, size.height * 0.62);
    canvas.drawCircle(stick, r, Paint()..color = const Color(0x401B1E33));
    canvas.drawCircle(
        stick,
        r,
        Paint()
          ..color = const Color(0x99FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.drawCircle(
        stick + Offset(0, -r * 0.35), r * 0.42, Paint()..color = Arcade.lime);
    _text(canvas, 'MOVE + AIM', stick + Offset(0, r + 14), 11, Colors.white);
    for (final (dy, label) in [(-1.0, 'aim up'), (1.0, 'aim down')]) {
      _text(canvas, label, stick + Offset(r + 30, dy * r * 0.7), 10,
          Arcade.muted);
    }

    final swing = Offset(size.width * 0.8, size.height * 0.6);
    final dink = Offset(size.width * 0.6, size.height * 0.7);
    canvas.drawCircle(swing, r * 0.8, Paint()..color = Arcade.lime);
    canvas.drawCircle(dink, r * 0.6, Paint()..color = Arcade.teal);
    canvas.drawArc(
        Rect.fromCircle(center: swing, radius: r * 0.8 + 6),
        -math.pi / 2,
        math.pi * 1.3,
        false,
        Paint()
          ..color = Arcade.orange
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round);
    _text(canvas, 'SWING', swing, 11, Arcade.ink);
    _text(canvas, 'DINK', dink, 10, Arcade.ink);
    _text(canvas, 'hold = power', swing + Offset(0, r * 0.8 + 16), 10,
        Arcade.muted);
    _text(
        canvas, 'soft drop', dink + Offset(0, r * 0.6 + 14), 10, Arcade.muted);

    final view = Rect.fromCenter(
        center: Offset(size.width * 0.82, size.height * 0.12),
        width: 70,
        height: 24);
    canvas.drawRRect(RRect.fromRectAndRadius(view, const Radius.circular(8)),
        Paint()..color = Arcade.panelEdge);
    _text(canvas, 'VIEW', view.center, 10, Colors.white);
  }

  void _scoreboard(Canvas canvas, Size size) {
    final box = Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: size.width * 0.62,
        height: size.height * 0.42);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(14)),
        Paint()..color = const Color(0xEE10153A));
    canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(14)),
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    final c = box.center;
    final step = box.width / 4;
    _text(canvas, '4', c + Offset(-step, -6), 30, Arcade.teal);
    _text(canvas, '2', c + Offset(0, -6), 30, Arcade.coral);
    _text(canvas, '1', c + Offset(step, -6), 30, accent);
    _text(canvas, 'SERVER', c + Offset(-step, 24), 9, Arcade.muted);
    _text(canvas, 'RECEIVER', c + Offset(0, 24), 9, Arcade.muted);
    _text(canvas, 'SERVER #', c + Offset(step, 24), 9, Arcade.muted);
  }

  void _player(Canvas canvas, Offset p, Color color, String? label,
      {Color? ring}) {
    if (ring != null) {
      canvas.drawCircle(
          p,
          13,
          Paint()
            ..color = ring
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3);
    }
    canvas.drawCircle(p, 8, Paint()..color = color);
    canvas.drawCircle(
        p,
        8,
        Paint()
          ..color = Arcade.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    if (label != null) {
      _text(canvas, label, p + const Offset(0, 18), 10, Colors.white);
    }
  }

  void _arrow(Canvas canvas, Offset a, Offset b, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final mid = Offset.lerp(a, b, 0.5)! + const Offset(0, -18);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
    canvas.drawPath(path, paint);
    final dir = (b - mid);
    final ang = math.atan2(dir.dy, dir.dx);
    for (final da in [2.6, -2.6]) {
      canvas.drawLine(
          b, b + Offset(math.cos(ang + da), math.sin(ang + da)) * 10, paint);
    }
  }

  void _bounce(Canvas canvas, Offset p, String n) {
    canvas.drawCircle(p, 10, Paint()..color = Arcade.lime);
    _text(canvas, n, p, 11, Arcade.ink);
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color c) {
    final tp = TextPainter(
      text:
          TextSpan(text: s, style: Arcade.label(size, color: c, spacing: 0.6)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _DiagramPainter old) =>
      old.kind != kind || old.accent != accent;
}
