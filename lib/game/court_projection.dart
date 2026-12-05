import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import 'court_geometry.dart';

/// How the match is drawn. Physics and rules are the same in both.
enum ViewMode {
  /// 2.5D side view: the 44 ft length runs left to right.
  side,

  /// From the local player's eyes, looking toward the net.
  firstPerson;

  String get label => this == side ? 'SIDE' : '1ST PERSON';
  ViewMode get next => this == side ? firstPerson : side;
}

/// Maps court feet (x, y, z) to screen pixels for the active [mode].
///
/// Side view: the 20 ft width recedes upward with a mild perspective squeeze,
/// and height lifts things straight up.
///
/// First person: a pinhole camera at the local player's head, facing along
/// that player's team's forward direction and pitched down a little. Things
/// behind the camera are not visible; use [visible] and the clip helpers.
class CourtProjection {
  ViewMode mode = ViewMode.side;
  Vector2 screen = Vector2(800, 400);

  // ---- side view
  double _unit = 10, _depthUnit = 8, _top = 120, _cx = 400;
  static const double _farScale = 0.84;

  // ---- first person
  /// Camera position in court feet, and the team whose forward it faces.
  double camX = 0, camY = Court.centerY;
  Team viewTeam = Team.a;
  static const double eyeHeight = 5.5;
  static const double eyeBehindFeet =
      1.5; // ft behind the feet, so the court ahead fits
  static const double _pitch = 0.32; // radians looking down
  static const double near = 0.5; // ft
  double _focal = 300, _centerY = 180;
  static final double _cosP = math.cos(_pitch), _sinP = math.sin(_pitch);

  bool get isFirstPerson => mode == ViewMode.firstPerson;

  void resize(Vector2 size) {
    screen = size.clone();
    _unit = size.x * 0.88 / (Court.length + 10);
    _cx = size.x / 2;
    _depthUnit = (size.y * 0.40 / Court.width).clamp(0.0, _unit * 0.95);
    _top = size.y * 0.34;

    _focal = size.x * 0.34;
    _centerY = size.y * 0.47;
  }

  /// Moves the first-person camera toward the player's head. [snap] jumps
  /// straight there (new rally, teleports).
  void follow(double px, double py, Team team, double dt, {bool snap = false}) {
    viewTeam = team;
    final tx = px - team.forward * eyeBehindFeet, ty = py;
    final far = (tx - camX).abs() + (ty - camY).abs() > 8;
    if (snap || far) {
      camX = tx;
      camY = ty;
      return;
    }
    final k = 1 - math.exp(-dt * 14);
    camX += (tx - camX) * k;
    camY += (ty - camY) * k;
  }

  // ------------------------------------------------------------------ side view math

  double rowScale(double y) =>
      _farScale + (1 - _farScale) * (y / Court.width).clamp(-0.4, 1.4);

  // ------------------------------------------------------------------ first-person math

  /// Camera space: (depth ahead, right, up), after the downward pitch.
  (double, double, double) _toCam(double x, double y, double z) {
    final f = viewTeam.forward;
    final d = (x - camX) * f, l = (y - camY) * f, h = z - eyeHeight;
    return (d * _cosP - h * _sinP, l, d * _sinP + h * _cosP);
  }

  Offset _camToScreen(double depth, double right, double up) {
    final dz = math.max(depth, near);
    return Offset(
        screen.x / 2 + _focal * right / dz, _centerY - _focal * up / dz);
  }

  /// Screen y of the horizon in first person (where the ground meets the sky).
  double get horizonY => _centerY - _focal * math.tan(_pitch);

  // ------------------------------------------------------------------ shared API

  /// Pixels per foot for something standing at (x, y).
  double scaleAt(double x, double y) {
    if (!isFirstPerson) return _unit * rowScale(y);
    final (depth, _, _) = _toCam(x, y, 0);
    return _focal / math.max(depth, near);
  }

  /// Whether (x, y, z) is in front of the camera (always true in side view).
  bool visible(double x, double y, [double z = 0]) =>
      !isFirstPerson || _toCam(x, y, z).$1 > near;

  Offset project(double x, double y, [double z = 0]) {
    if (isFirstPerson) {
      final (d, r, u) = _toCam(x, y, z);
      return _camToScreen(d, r, u);
    }
    final rs = rowScale(y);
    return Offset(
      _cx + (x - Court.netX) * _unit * rs,
      _top + y * _depthUnit - z * _unit * rs,
    );
  }

  /// Draw order for something standing at (x, y): higher draws on top.
  int depthPriority(double x, double y) {
    if (!isFirstPerson) return (y * 10).round();
    return (-_toCam(x, y, 0).$1 * 10).round();
  }

  /// Screen direction (+1 right, -1 left) that a player of [team] faces, used
  /// for which side the paddle arm is on. In first person, players facing
  /// away (teammates) hold it on the right; opponents facing us, on the left.
  double facing(Team team) {
    if (!isFirstPerson) return team.forward;
    return team == viewTeam ? 1 : -1;
  }

  /// Projects a court polygon, clipping it against the near plane in first
  /// person. Returns null when nothing of it is visible.
  List<Offset>? polygon(List<(double, double, double)> pts) {
    if (!isFirstPerson) return [for (final (x, y, z) in pts) project(x, y, z)];
    final cam = [for (final (x, y, z) in pts) _toCam(x, y, z)];
    final out = <(double, double, double)>[];
    for (var i = 0; i < cam.length; i++) {
      final a = cam[i], b = cam[(i + 1) % cam.length];
      final aIn = a.$1 >= near, bIn = b.$1 >= near;
      if (aIn) out.add(a);
      if (aIn != bIn) out.add(_lerpToNear(a, b));
    }
    if (out.length < 3) return null;
    return [for (final (d, r, u) in out) _camToScreen(d, r, u)];
  }

  /// Projects a court segment, clipped against the near plane.
  (Offset, Offset)? segment(
      double x0, double y0, double z0, double x1, double y1, double z1) {
    if (!isFirstPerson) return (project(x0, y0, z0), project(x1, y1, z1));
    var a = _toCam(x0, y0, z0), b = _toCam(x1, y1, z1);
    if (a.$1 < near && b.$1 < near) return null;
    if (a.$1 < near) a = _lerpToNear(a, b);
    if (b.$1 < near) b = _lerpToNear(a, b);
    return (_camToScreen(a.$1, a.$2, a.$3), _camToScreen(b.$1, b.$2, b.$3));
  }

  static (double, double, double) _lerpToNear(
      (double, double, double) a, (double, double, double) b) {
    final t = (near - a.$1) / (b.$1 - a.$1);
    return (near, a.$2 + (b.$2 - a.$2) * t, a.$3 + (b.$3 - a.$3) * t);
  }
}
