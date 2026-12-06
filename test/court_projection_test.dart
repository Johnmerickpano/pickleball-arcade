import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pickleball_arcade/game/court_geometry.dart';
import 'package:pickleball_arcade/game/court_projection.dart';

void main() {
  // A typical landscape phone in logical pixels.
  final size = Vector2(800, 360);

  bool onScreen(Offset o) =>
      o.dx >= 0 && o.dx <= size.x && o.dy >= 0 && o.dy <= size.y;

  CourtProjection firstPerson(double px, double py, Team team) {
    final p = CourtProjection()
      ..resize(size)
      ..mode = ViewMode.firstPerson;
    p.follow(px, py, team, 0, snap: true);
    return p;
  }

  test('side view keeps the original 2.5D mapping', () {
    final p = CourtProjection()..resize(size);
    final unit = size.x * 0.88 / (Court.length + 10);
    final o = p.project(Court.netX, 0);
    expect(o.dx, closeTo(size.x / 2, 1e-9));
    expect(o.dy, closeTo(size.y * 0.34, 1e-9));
    expect(p.scaleAt(0, 0), closeTo(unit * 0.84, 1e-9));
    expect(p.facing(Team.a), 1);
    expect(p.facing(Team.b), -1);
  });

  test(
      'first person from team A baseline sees the whole far court and the held ball',
      () {
    final p = firstPerson(-1.2, 15, Team.a);
    for (final (x, y) in [
      (Court.length, 0.0),
      (Court.length, Court.width),
      (Court.netX, 0.0),
      (Court.netX, Court.width)
    ]) {
      expect(p.visible(x, y), isTrue);
      expect(onScreen(p.project(x, y)), isTrue, reason: 'corner ($x, $y)');
    }
    expect(onScreen(p.project(Court.netX, 10, Court.netHeight)), isTrue);
    // Serve ball held at waist height just in front of the server.
    expect(onScreen(p.project(-0.1, 15, 2.4)), isTrue);
    // Far court is above (smaller y than) the near court.
    expect(
        p.project(Court.length, 10).dy, lessThan(p.project(Court.netX, 10).dy));
  });

  test('first person mirrors for team B: its right hand (-y) is screen right',
      () {
    final p = firstPerson(Court.length + 1.2, 5, Team.b);
    expect(p.project(Court.netX, 0).dx,
        greaterThan(p.project(Court.netX, Court.width).dx));
    expect(onScreen(p.project(0, 0)), isTrue);
    expect(p.facing(Team.b), 1);
    expect(p.facing(Team.a), -1);
  });

  test('first person clips what is behind the camera', () {
    final p = firstPerson(10, 10, Team.a);
    expect(p.visible(5, 10), isFalse);
    expect(p.segment(0, 0, 0, 5, 0, 0), isNull);
    final seg = p.segment(0, 0, 0, Court.length, 0, 0);
    expect(seg, isNotNull);
    final poly = p.polygon([
      (0, 0, 0),
      (Court.length, 0, 0),
      (Court.length, Court.width, 0),
      (0, Court.width, 0)
    ]);
    expect(poly, isNotNull);
    expect(poly!.length, greaterThanOrEqualTo(4));
  });

  test('first person draws nearer things on top', () {
    final p = firstPerson(5, 10, Team.a);
    expect(p.depthPriority(12, 10), greaterThan(p.depthPriority(30, 10)));
  });
}
