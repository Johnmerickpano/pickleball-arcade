import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../app/sfx.dart';
import '../network/firebase_bootstrap.dart';
import 'arcade_theme.dart';
import 'main_menu_screen.dart';

/// Animated intro: the icon smashes in, a shock ring and sparks burst out,
/// then the title rises. The app loads (settings, Firebase, audio) at the
/// same time and the menu fades in once both are done. Tap to skip the rest.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600))
    ..addListener(_onTick);

  late final Future<void> _loading = _load();
  bool _impactPlayed = false;
  bool _leaving = false;

  static Future<void> _load() async {
    await AppSettings.instance.load();
    await FirebaseBootstrap.init();
    await Sfx.instance.init();
  }

  @override
  void initState() {
    super.initState();
    _finishWhenReady();
  }

  Future<void> _finishWhenReady() async {
    await Future.wait([_loading, _anim.forward().orCancel.catchError((_) {})]);
    _goToMenu();
  }

  void _onTick() {
    // The icon lands at ~30%: pop sound once audio is ready.
    if (!_impactPlayed && _anim.value >= 0.3) {
      _impactPlayed = true;
      Sfx.instance.play(Sound.hit);
    }
  }

  void _skip() {
    if (_anim.value < 0.95)
      _anim.animateTo(1, duration: const Duration(milliseconds: 250));
  }

  void _goToMenu() {
    if (_leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, __, ___) => const MainMenuScreen(),
      transitionsBuilder: (_, a, __, child) =>
          FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  /// 0..1 progress of [t] inside the window [a, b].
  double _seg(double t, double a, double b) =>
      ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Arcade.night,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = _anim.value;
            final size = MediaQuery.sizeOf(context);
            final iconSize = math.min(size.height * 0.46, 190.0);

            final drop = _seg(t, 0.0, 0.32);
            final iconScale = Curves.elasticOut.transform(drop) * 0.85 +
                0.15 * drop; // overshoots, settles at 1
            final iconTurn = (1 - Curves.easeOutBack.transform(drop)) * -0.6;
            final title = Curves.easeOutCubic.transform(_seg(t, 0.42, 0.72));
            final bar = _seg(t, 0.5, 1.0);
            // Gentle float once landed.
            final bob = math.sin(t * math.pi * 4) * 4 * _seg(t, 0.4, 0.6);

            return Stack(children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _BurstPainter(
                    t: t,
                    center: Offset(size.width / 2, size.height * 0.40 + bob),
                    iconSize: iconSize,
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(0, -0.2),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Transform.translate(
                    offset: Offset(0, bob),
                    child: Transform.rotate(
                      angle: iconTurn,
                      child: Transform.scale(
                        scale: iconScale,
                        child: Container(
                          width: iconSize,
                          height: iconSize,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(iconSize * 0.2),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    Arcade.lime.withValues(alpha: 0.35 * drop),
                                blurRadius: 40,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: Image.asset('assets/icon/splash.png'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Opacity(
                    opacity: title,
                    child: Transform.translate(
                      offset: Offset(0, 30 * (1 - title)),
                      child: const TitleLogo(scale: 0.62),
                    ),
                  ),
                ]),
              ),
              Positioned(
                left: size.width * 0.35,
                right: size.width * 0.35,
                bottom: 26,
                child: Opacity(
                  opacity: _seg(t, 0.5, 0.6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: bar,
                      minHeight: 5,
                      color: Arcade.lime,
                      backgroundColor: Arcade.panelEdge,
                    ),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// Background glow, the shock ring when the icon lands, and sparks.
class _BurstPainter extends CustomPainter {
  _BurstPainter(
      {required this.t, required this.center, required this.iconSize});
  final double t;
  final Offset center;
  final double iconSize;

  static final _sparks = List.generate(26, (i) {
    final r = math.Random(i * 31 + 5);
    return (
      angle: r.nextDouble() * math.pi * 2,
      speed: 0.6 + r.nextDouble() * 0.9,
      size: 2.0 + r.nextDouble() * 3.5,
      color: [
        Arcade.lime,
        Arcade.orange,
        Arcade.teal,
        Arcade.coral,
        Colors.white
      ][i % 5],
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Soft purple-to-night glow behind everything.
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(colors: const [
            Color(0xFF3B1F78),
            Arcade.night,
          ], stops: const [
            0,
            1
          ]).createShader(
              Rect.fromCircle(center: center, radius: size.width * 0.55)));

    // Impact happens at t = 0.3.
    final since = t - 0.3;
    if (since <= 0) return;

    for (var i = 0; i < 2; i++) {
      final k = ((since - i * 0.08) / 0.4).clamp(0.0, 1.0);
      if (k <= 0 || k >= 1) continue;
      final radius = iconSize * (0.55 + Curves.easeOut.transform(k) * 1.4);
      canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = (i == 0 ? Arcade.lime : Arcade.teal)
                .withValues(alpha: (1 - k) * 0.8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6 * (1 - k) + 1);
    }

    final k = (since / 0.6).clamp(0.0, 1.0);
    if (k >= 1) return;
    final ease = Curves.easeOutCubic.transform(k);
    for (final s in _sparks) {
      final dist = iconSize * (0.45 + ease * 1.5 * s.speed);
      final p = center + Offset(math.cos(s.angle), math.sin(s.angle)) * dist;
      final paint = Paint()..color = s.color.withValues(alpha: 1 - k);
      // Four-point star.
      final r = s.size * (1.4 - k);
      final path = Path()
        ..moveTo(p.dx, p.dy - r * 2)
        ..lineTo(p.dx + r * 0.5, p.dy - r * 0.5)
        ..lineTo(p.dx + r * 2, p.dy)
        ..lineTo(p.dx + r * 0.5, p.dy + r * 0.5)
        ..lineTo(p.dx, p.dy + r * 2)
        ..lineTo(p.dx - r * 0.5, p.dy + r * 0.5)
        ..lineTo(p.dx - r * 2, p.dy)
        ..lineTo(p.dx - r * 0.5, p.dy - r * 0.5)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) =>
      old.t != t || old.center != center;
}
