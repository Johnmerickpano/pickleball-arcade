import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../game/court_projection.dart';
import '../game/pickleball_game.dart';
import 'arcade_theme.dart';

/// Action buttons (bottom-right, or bottom-left when left-handed). The\n/// joystick on the other side lives in Flame.
/// Listener (not GestureDetector) so presses register while the other thumb
/// is on the joystick.
class ControlsOverlay extends StatelessWidget {
  const ControlsOverlay({super.key, required this.game});
  final PickleballGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(children: [
        Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 22, left: 20),
            child: GestureDetector(
              onTap: game.pause,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xE6141A46),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF3A4590), width: 2),
                ),
                child: const Icon(Icons.pause_rounded, color: Colors.white),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 22, right: 20),
            child: _ViewToggle(game: game),
          ),
        ),
        _actions(),
      ]),
    );
  }

  /// DINK + SWING. Right-handed: bottom-right with SWING outermost.
  /// Left-handed: mirrored to the bottom-left (the joystick moves right).
  Widget _actions() {
    final settings = AppSettings.instance;
    final scale = settings.controlSize.value.scale;
    final left = settings.leftHanded.value;
    final dink = _ActionButton(
      label: 'DINK',
      icon: Icons.south_rounded,
      size: 82 * scale,
      color: Arcade.teal,
      onDown: game.dinkPressed,
    );
    final swing = ValueListenableBuilder<double>(
      valueListenable: game.swingCharge,
      builder: (_, charge, __) => _ActionButton(
        label: 'SWING',
        icon: Icons.sports_tennis_rounded,
        size: 112 * scale,
        color: Arcade.lime,
        charge: charge,
        onDown: game.swingDown,
        onUp: game.swingUp,
      ),
    );
    const gap = SizedBox(width: 18);
    return Align(
      alignment: left ? Alignment.bottomLeft : Alignment.bottomRight,
      child: Padding(
        padding: left
            ? const EdgeInsets.only(left: 28, bottom: 22)
            : const EdgeInsets.only(right: 28, bottom: 22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: left ? [swing, gap, dink] : [dink, gap, swing],
        ),
      ),
    );
  }
}

/// Switches between side view and first person mid-match.
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.game});
  final PickleballGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ViewMode>(
      valueListenable: game.viewMode,
      builder: (_, mode, __) => GestureDetector(
        onTap: game.toggleView,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xE6141A46),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF3A4590), width: 2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
                mode == ViewMode.side
                    ? Icons.videocam_rounded
                    : Icons.visibility_rounded,
                size: 18,
                color: Arcade.lime),
            const SizedBox(width: 6),
            Text(mode.label, style: Arcade.label(12)),
            const SizedBox(width: 6),
            const Icon(Icons.swap_horiz_rounded, size: 16, color: Arcade.muted),
          ]),
        ),
      ),
    );
  }
}

/// Round arcade button. Listener (not GestureDetector) so it fires while the
/// other thumb is on the joystick. [charge] draws a power ring around it.
class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.size,
    required this.color,
    required this.onDown,
    this.onUp,
    this.charge = 0,
  });

  final String label;
  final IconData icon;
  final double size;
  final Color color;
  final VoidCallback onDown;
  final VoidCallback? onUp;
  final double charge;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _down = false;

  void _release() {
    setState(() => _down = false);
    widget.onUp?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    return Listener(
      onPointerDown: (_) {
        setState(() => _down = true);
        widget.onDown();
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _ChargeRingPainter(widget.charge),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: AnimatedScale(
              scale: _down ? 0.92 : 1,
              duration: const Duration(milliseconds: 70),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.3, -0.4),
                    colors: [
                      Color.lerp(c, Colors.white, 0.35)!,
                      c,
                      Color.lerp(c, Colors.black, 0.25)!
                    ],
                    stops: const [0, 0.6, 1],
                  ),
                  border: Border.all(color: Arcade.ink, width: 3),
                  boxShadow: [
                    BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 14),
                    const BoxShadow(
                        color: Color(0x88000000),
                        blurRadius: 6,
                        offset: Offset(0, 4)),
                  ],
                ),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(widget.icon,
                          color: Arcade.ink, size: widget.size * 0.3),
                      Text(widget.label,
                          style: Arcade.label(widget.size * 0.13,
                              color: Arcade.ink, spacing: 1)),
                    ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChargeRingPainter extends CustomPainter {
  _ChargeRingPainter(this.charge);
  final double charge;

  @override
  void paint(Canvas canvas, Size size) {
    if (charge <= 0) return;
    final rect = Offset.zero & size;
    final ring = rect.deflate(3);
    canvas.drawArc(
        ring,
        0,
        6.2832,
        false,
        Paint()
          ..color = const Color(0x55000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6);
    canvas.drawArc(
        ring,
        -1.5708,
        6.2832 * charge,
        false,
        Paint()
          ..color = Color.lerp(Arcade.orange, const Color(0xFFFF3B3B), charge)!
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 6);
  }

  @override
  bool shouldRepaint(covariant _ChargeRingPainter old) => old.charge != charge;
}
