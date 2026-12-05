import 'ball_physics.dart';
import 'court_geometry.dart';

enum ShotType { serve, drive, dink, lob }

class ShotVelocity {
  const ShotVelocity(this.vx, this.vy, this.vz);
  final double vx, vy, vz;
}

/// Solves launch velocity to land at (tx, ty) after [flightTime] seconds,
/// lengthening the flight (raising the arc) until the ball clears the net.
abstract final class ShotPlanner {
  static ShotVelocity solve({
    required double x,
    required double y,
    required double z,
    required double tx,
    required double ty,
    required double flightTime,
    double netClearance = 0.35,
  }) {
    const g = BallPhysics.gravity;
    var t = flightTime;
    var v = const ShotVelocity(0, 0, 0);
    for (var i = 0; i < 16; i++) {
      final vx = (tx - x) / t;
      final vy = (ty - y) / t;
      final vz = (-z + 0.5 * g * t * t) / t;
      v = ShotVelocity(vx, vy, vz);
      final crossesNet = (x - Court.netX) * (tx - Court.netX) < 0;
      if (!crossesNet) break;
      final tn = (Court.netX - x) / vx;
      final zn = z + vz * tn - 0.5 * g * tn * tn;
      if (zn >= Court.netHeight + netClearance) break;
      t *= 1.12;
    }
    return v;
  }

  /// Picks a landing target + flight time for a rally shot, then solves it.
  /// [power] 0..1, [aim] -1..1 (lateral bias: -1 far sideline, +1 near).
  static ShotVelocity rallyShot({
    required Team hitter,
    required BallState from,
    required ShotType type,
    required double power,
    required double aim,
    double jitter = 0,
  }) {
    final f = hitter.forward;
    double depth, time;
    switch (type) {
      case ShotType.dink:
        depth = 2.5 + 3.5 * power; // lands inside opponent's kitchen
        time = 1.05;
      case ShotType.lob:
        depth = 18.5;
        time = 1.8;
      case ShotType.drive:
      case ShotType.serve:
        depth = _lerp(13, 20.5, power);
        time = _lerp(1.05, 0.62, power);
    }
    final tx = Court.netX + f * (depth + jitter);
    final ty = (from.y + aim * 6 + jitter).clamp(1.2, Court.width - 1.2);
    return solve(
      x: from.x,
      y: from.y,
      z: from.z,
      tx: tx,
      ty: ty,
      flightTime: time,
      netClearance: type == ShotType.dink ? 0.25 : 0.4,
    );
  }

  static double _lerp(double a, double b, double t) =>
      a + (b - a) * t.clamp(0.0, 1.0);
}
