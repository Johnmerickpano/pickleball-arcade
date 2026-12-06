import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/sfx.dart';

import '../game/art/character_art.dart';
import '../game/art/skins.dart';

/// Shared look for every screen: colors, the Material theme, and a few
/// arcade-style building blocks.
abstract final class Arcade {
  static const night = Color(0xFF0E1236);
  static const dusk = Color(0xFF2A1E5C);
  static const panel = Color(0xFF1B2150);
  static const panelEdge = Color(0xFF3A4590);
  static const lime = ArtColors.lime;
  static const teal = ArtColors.teamA;
  static const coral = ArtColors.teamB;
  static const orange = Color(0xFFFF9F1C);
  static const ink = ArtColors.ink;
  static const cream = ArtColors.cream;
  static const muted = Color(0xFFA9B0D9);

  static ThemeData theme() {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: lime,
        brightness: Brightness.dark,
        primary: lime,
        secondary: teal,
        tertiary: coral,
        surface: panel,
      ),
      scaffoldBackgroundColor: night,
    );
    return base.copyWith(
      textTheme: base.textTheme
          .apply(bodyColor: Colors.white, displayColor: Colors.white),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF12173F),
        labelStyle: const TextStyle(color: muted),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: lime, width: 2)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      snackBarTheme: const SnackBarThemeData(
          backgroundColor: panel,
          contentTextStyle: TextStyle(color: Colors.white)),
    );
  }

  static TextStyle label(double size,
          {Color color = Colors.white, double spacing = 1.2}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        letterSpacing: spacing,
        color: color,
      );
}

/// Dusk gradient with faint court lines and a lime glow, behind every menu.
class ArcadeBackground extends StatelessWidget {
  const ArcadeBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BackgroundPainter(), child: child);
}

class _BackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
        r,
        Paint()
          ..shader = ui.Gradient.linear(
              Offset.zero,
              Offset(0, size.height),
              const [Arcade.night, Arcade.dusk, Color(0xFF4B2C6F)],
              const [0, 0.6, 1]));
    canvas.drawCircle(
        Offset(size.width * 0.8, size.height * 0.15),
        size.height * 0.7,
        Paint()
          ..shader = ui.Gradient.radial(
              Offset(size.width * 0.8, size.height * 0.15),
              size.height * 0.7,
              const [Color(0x33D7F542), Color(0x00D7F542)]));

    // A court seen from above, very faint, tilted across the screen.
    canvas.save();
    canvas.translate(size.width * 0.5, size.height * 0.62);
    canvas.rotate(-0.12);
    final w = size.width * 0.95, h = w * 20 / 44;
    final court = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    final line = Paint()
      ..color = const Color(0x14FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRect(court, line);
    canvas.drawLine(Offset(0, -h / 2), Offset(0, h / 2), line);
    final k = w * 7 / 44;
    canvas.drawLine(Offset(-k, -h / 2), Offset(-k, h / 2), line);
    canvas.drawLine(Offset(k, -h / 2), Offset(k, h / 2), line);
    canvas.drawLine(Offset(-w / 2, 0), Offset(-k, 0), line);
    canvas.drawLine(Offset(k, 0), Offset(w / 2, 0), line);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Chunky button with a darker base that it sinks into when pressed.
class ArcadeButton extends StatefulWidget {
  const ArcadeButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.subtitle,
    this.color = Arcade.lime,
    this.foreground = Arcade.ink,
    this.height = 56,
    this.compact = false,
  });

  final String label;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color color, foreground;
  final double height;
  final bool compact;

  @override
  State<ArcadeButton> createState() => _ArcadeButtonState();
}

class _ArcadeButtonState extends State<ArcadeButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final face = enabled ? widget.color : const Color(0xFF3B4170);
    final fg = enabled ? widget.foreground : const Color(0xFF8C92BD);
    final base = Color.lerp(face, Colors.black, 0.45)!;
    const depth = 5.0;
    final sink = _down ? depth - 1 : 0.0;

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: enabled
          ? () {
              Sfx.instance.play(Sound.click, volume: 0.6);
              widget.onPressed!();
            }
          : null,
      child: SizedBox(
        height: widget.height + depth,
        child: Stack(children: [
          Positioned.fill(
            top: depth,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    color: base,
                    borderRadius: BorderRadius.circular(widget.height / 2.6))),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 60),
            left: 0,
            right: 0,
            top: sink,
            height: widget.height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.height / 2.6),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(face, Colors.white, 0.25)!, face],
                ),
                border: Border.all(
                    color: Arcade.ink.withValues(alpha: 0.5), width: 2),
              ),
              child: Padding(
                padding:
                    EdgeInsets.symmetric(horizontal: widget.compact ? 12 : 18),
                child: Row(
                  mainAxisAlignment: widget.compact
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon,
                          color: fg, size: widget.compact ? 20 : 26),
                      SizedBox(width: widget.compact ? 8 : 14),
                    ],
                    Flexible(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: widget.compact
                            ? CrossAxisAlignment.center
                            : CrossAxisAlignment.start,
                        children: [
                          Text(widget.label,
                              overflow: TextOverflow.ellipsis,
                              style: Arcade.label(widget.compact ? 14 : 16,
                                  color: fg)),
                          if (widget.subtitle != null)
                            Text(widget.subtitle!,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: fg.withValues(alpha: 0.75),
                                    fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Rounded translucent card used for groups of controls.
class ArcadePanel extends StatelessWidget {
  const ArcadePanel(
      {super.key,
      required this.child,
      this.title,
      this.padding = const EdgeInsets.all(16),
      this.accent,
      this.trailing});
  final Widget child;
  final String? title;

  /// Optional widget at the right end of the title bar.
  final Widget? trailing;
  final EdgeInsets padding;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Arcade.panel.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent ?? Arcade.panelEdge, width: 2),
        boxShadow: const [
          BoxShadow(
              color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 6))
        ],
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            SizedBox(
              height: trailing == null ? null : 26,
              child: Row(children: [
                Expanded(
                  child: Text(title!,
                      overflow: TextOverflow.ellipsis,
                      style: Arcade.label(12,
                          color: accent ?? Arcade.muted, spacing: 2.5)),
                ),
                if (trailing != null) trailing!,
              ]),
            ),
            SizedBox(height: trailing == null ? 10 : 6),
          ],
          child,
        ],
      ),
    );
  }
}

/// Top bar for sub-screens: back button and a title.
class ArcadeTopBar extends StatelessWidget {
  const ArcadeTopBar({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 16, 4),
      child: Row(children: [
        IconButton.filledTonal(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        const SizedBox(width: 12),
        Text(title, style: Arcade.label(22, spacing: 2)),
        const Spacer(),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// "PICKLEBALL ARCADE" with a paddle and ball.
class TitleLogo extends StatelessWidget {
  const TitleLogo({super.key, this.scale = 1});
  final double scale;

  @override
  Widget build(BuildContext context) {
    final big = 44.0 * scale;
    Widget outlined(String text, double size, Color fill, double spacing) =>
        Stack(children: [
          Text(text,
              style: TextStyle(
                  fontSize: size,
                  fontWeight: FontWeight.w900,
                  letterSpacing: spacing,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = size * 0.16
                    ..strokeJoin = StrokeJoin.round
                    ..color = Arcade.ink)),
          Text(text,
              style: TextStyle(
                fontSize: size,
                fontWeight: FontWeight.w900,
                letterSpacing: spacing,
                color: fill,
                shadows: [
                  Shadow(color: fill.withValues(alpha: 0.6), blurRadius: 18)
                ],
              )),
        ]);

    return Row(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: big * 1.5,
        height: big * 1.9,
        child: CustomPaint(painter: _LogoPaddlePainter()),
      ),
      SizedBox(width: 6 * scale),
      Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            outlined('PICKLEBALL', big, Arcade.lime, 2),
            Transform.rotate(
              angle: -0.04,
              child: Container(
                margin: EdgeInsets.only(top: 2 * scale, left: 4 * scale),
                padding: EdgeInsets.symmetric(
                    horizontal: 12 * scale, vertical: 2 * scale),
                decoration: BoxDecoration(
                  color: Arcade.coral,
                  borderRadius: BorderRadius.circular(8 * scale),
                  border: Border.all(color: Arcade.ink, width: 3 * scale),
                ),
                child: Text('ARCADE',
                    style: Arcade.label(big * 0.45, spacing: 8 * scale)),
              ),
            ),
          ]),
    ]);
  }
}

class _LogoPaddlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / 1.9;
    final dir = Offset(math.sin(0.5), -math.cos(0.5));
    paintPaddle(
        canvas, Offset(size.width * 0.3, size.height * 0.95), dir, s * 0.95,
        face: Arcade.teal);
    paintBall(canvas, Offset(size.width * 0.85, size.height * 0.22), s * 0.24);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A character standing on a little spotlight, for menus and lobby seats.
class CharacterPortrait extends StatelessWidget {
  const CharacterPortrait({
    super.key,
    required this.seat,
    this.facing = 1,
    this.swing = 0.9,
    this.view = CharacterView.profile,
    this.glow,
    this.kit,
  });

  /// Seat whose default look is shown when no [kit] is given.
  final String seat;
  final Kit? kit;
  final double facing, swing;
  final CharacterView view;
  final Color? glow;

  @override
  Widget build(BuildContext context) => CustomPaint(
      painter:
          _PortraitPainter(kit ?? Kit.forSeat(seat), facing, swing, view, glow),
      size: Size.infinite);
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.kit, this.facing, this.swing, this.view, this.glow);
  final Kit kit;
  final double facing, swing;
  final CharacterView view;
  final Color? glow;

  @override
  void paint(Canvas canvas, Size size) {
    // Character is about 7 ft tall with the raised paddle; fit that.
    final s = math.min(size.height / 7.2, size.width / 3.6);
    final feet = Offset(size.width / 2, size.height - s * 0.5);
    final g = glow;
    if (g != null) {
      canvas.drawOval(
          Rect.fromCenter(center: feet, width: s * 3.4, height: s * 0.9),
          Paint()
            ..shader = ui.Gradient.radial(feet, s * 1.7,
                [g.withValues(alpha: 0.7), g.withValues(alpha: 0)]));
    }
    paintCharacter(canvas,
        feet: feet,
        s: s,
        look: kit.look,
        paddle: kit.paddle,
        facing: facing,
        view: view,
        swingAngle: swing);
  }

  @override
  bool shouldRepaint(covariant _PortraitPainter old) =>
      old.kit.encode() != kit.encode() ||
      old.facing != facing ||
      old.swing != swing ||
      old.view != view ||
      old.glow != glow;
}

/// Seat badge color for a seat key like "a0".
Color seatColor(String seat) =>
    seat.startsWith('a') ? Arcade.teal : Arcade.coral;
