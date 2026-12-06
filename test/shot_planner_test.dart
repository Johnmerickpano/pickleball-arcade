import 'package:flutter_test/flutter_test.dart';
import 'package:pickleball_arcade/game/ball_physics.dart';
import 'package:pickleball_arcade/game/court_geometry.dart';
import 'package:pickleball_arcade/game/shot_planner.dart';

/// Flies a ball with the real integrator until its first bounce or the net.
(StepEvent, BallState) fly(BallState b) {
  for (var i = 0; i < 2000; i++) {
    final e = BallPhysics.step(b, BallPhysics.maxStep);
    if (e != StepEvent.none) return (e, b);
  }
  return (StepEvent.none, b);
}

void main() {
  test('solved shots clear the net and land near the target', () {
    for (final (z, tx, t) in [
      (2.4, 35.0, 1.25),
      (1.0, 40.0, 0.62),
      (0.5, 24.0, 1.05)
    ]) {
      final from = BallState(x: 3, y: 12, z: z);
      final v =
          ShotPlanner.solve(x: 3, y: 12, z: z, tx: tx, ty: 6, flightTime: t);
      final b = from
        ..vx = v.vx
        ..vy = v.vy
        ..vz = v.vz;
      final (event, landed) = fly(b);
      expect(event, StepEvent.bounce, reason: 'shot to $tx hit the net');
      expect((landed.x - tx).abs(), lessThan(1.0));
      expect(Court.sideOf(landed.x), Team.b);
    }
  });

  test('dinks from the kitchen line land in the opponent kitchen', () {
    final from = BallState(x: 14, y: 10, z: 1.0);
    final v = ShotPlanner.rallyShot(
        hitter: Team.a, from: from, type: ShotType.dink, power: 0.5, aim: 0);
    final (event, landed) = fly(from
      ..vx = v.vx
      ..vy = v.vy
      ..vz = v.vz);
    expect(event, StepEvent.bounce);
    expect(landed.x, inInclusiveRange(Court.netX, Court.kitchenLineX(Team.b)));
  });

  test('team B drives travel toward -x', () {
    final from = BallState(x: 40, y: 10, z: 2);
    final v = ShotPlanner.rallyShot(
        hitter: Team.b, from: from, type: ShotType.drive, power: 0.8, aim: 0);
    expect(v.vx, lessThan(0));
  });
}
