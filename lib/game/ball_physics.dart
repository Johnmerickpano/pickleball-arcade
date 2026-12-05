import 'court_geometry.dart';

/// Mutable ball state in feet / feet-per-second.
class BallState {
  BallState({
    this.x = 0,
    this.y = 0,
    this.z = 0,
    this.vx = 0,
    this.vy = 0,
    this.vz = 0,
    this.rolling = false,
  });

  double x, y, z, vx, vy, vz;
  bool rolling;

  BallState copy() =>
      BallState(x: x, y: y, z: z, vx: vx, vy: vy, vz: vz, rolling: rolling);
}

enum StepEvent { none, bounce, net }

/// Deterministic, dt-driven ball integration shared by the live ball and the
/// AI's trajectory predictor. No air drag, so [ShotPlanner] solutions are exact.
abstract final class BallPhysics {
  /// Arcade gravity (real is ~32 ft/s²; lower = floatier, more readable).
  static const double gravity = 22;
  static const double restitution = 0.7;
  static const double bounceFriction = 0.72;
  static const double rollFriction = 3.0;
  static const double minBounceVz = 1.2;
  static const double maxStep = 1 / 120;

  static StepEvent step(BallState b, double dt) {
    if (b.rolling) {
      final k = (1 - rollFriction * dt).clamp(0.0, 1.0);
      b.vx *= k;
      b.vy *= k;
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      b.z = 0;
      return StepEvent.none;
    }

    final px = b.x, pz = b.z;
    b.vz -= gravity * dt;
    b.x += b.vx * dt;
    b.y += b.vy * dt;
    b.z += b.vz * dt;

    // Net crossing test (the net spans the court width plus the posts).
    if ((px - Court.netX) * (b.x - Court.netX) < 0 &&
        b.y >= -1 &&
        b.y <= Court.width + 1) {
      final f = (Court.netX - px) / (b.x - px);
      final zAtNet = pz + (b.z - pz) * f;
      if (zAtNet < Court.netHeight) {
        final dir = b.vx.sign;
        b.x = Court.netX - dir * 0.2;
        b.vx = -b.vx * 0.15;
        b.vy *= 0.3;
        return StepEvent.net;
      }
    }

    if (b.z <= 0 && b.vz < 0) {
      b.z = 0;
      b.vz = -b.vz * restitution;
      b.vx *= bounceFriction;
      b.vy *= bounceFriction;
      if (b.vz < minBounceVz) {
        b.vz = 0;
        b.rolling = true;
      }
      return StepEvent.bounce;
    }
    return StepEvent.none;
  }
}

/// One predicted point on a trajectory.
class TrajectorySample {
  const TrajectorySample(this.t, this.x, this.y, this.z, this.bounces);
  final double t, x, y, z;
  final int bounces;
}

abstract final class TrajectoryPredictor {
  static List<TrajectorySample> predict(BallState start,
      {double horizon = 2.6, double dt = 1 / 60}) {
    final b = start.copy();
    final out = <TrajectorySample>[];
    var bounces = 0;
    for (var t = dt; t <= horizon; t += dt) {
      final e = BallPhysics.step(b, dt);
      if (e == StepEvent.net) break;
      if (e == StepEvent.bounce) bounces += b.rolling ? 2 : 1;
      out.add(TrajectorySample(t, b.x, b.y, b.z, bounces));
      if (bounces >= 2) break;
    }
    return out;
  }
}
