/// Pure court geometry in FEET. No Flutter/Flame imports so it is unit-testable.
///
/// Coordinate system (top-down):
///   x: 0 .. 44  along the court length (left baseline -> right baseline)
///   y: 0 .. 20  across the court width (0 = far sideline, 20 = near sideline)
///   z: height above the ground
/// Team A defends x < 22 and hits toward +x. Team B defends x > 22.
library;

enum Team { a, b }

extension TeamX on Team {
  Team get other => this == Team.a ? Team.b : Team.a;

  /// +1 when this team hits toward increasing x.
  double get forward => this == Team.a ? 1.0 : -1.0;
}

/// Server/receiver half of the court, named from the player's own point of view.
enum CourtSide { right, left }

/// Seats are encoded as "a0", "a1", "b0", "b1" (team + slot).
(Team, int) parseSeat(String seat) =>
    (seat[0] == 'a' ? Team.a : Team.b, int.parse(seat.substring(1)));

String seatKey(Team t, int slot) => '${t.name}$slot';

abstract final class Court {
  static const double length = 44;
  static const double width = 20;
  static const double netX = 22;
  static const double centerY = 10;
  static const double kitchenDepth = 7;

  /// 34" at center / 36" at posts. Arcade-averaged.
  static const double netHeight = 2.95;

  static Team sideOf(double x) => x < netX ? Team.a : Team.b;

  /// Lines are IN.
  static bool inBounds(double x, double y) =>
      x >= 0 && x <= length && y >= 0 && y <= width;

  static double kitchenLineX(Team t) =>
      t == Team.a ? netX - kitchenDepth : netX + kitchenDepth;

  static double baselineX(Team t) => t == Team.a ? 0 : length;

  /// The kitchen line belongs to the kitchen: touching it counts.
  static bool footInKitchen(Team t, double footX, {double halfWidth = 0.5}) =>
      t == Team.a
          ? footX + halfWidth >= kitchenLineX(Team.a)
          : footX - halfWidth <= kitchenLineX(Team.b);

  /// Y-range of a team's right/left half. Team A faces +x, so its right hand
  /// points to +y (near side). Team B faces -x, so its right is the far side.
  /// Serving from your right into the receiver's right is therefore diagonal.
  static (double, double) halfY(Team t, CourtSide s) {
    final near = (t == Team.a) == (s == CourtSide.right);
    return near ? (centerY, width) : (0, centerY);
  }

  static double halfCenterY(Team t, CourtSide s) {
    final (y0, y1) = halfY(t, s);
    return (y0 + y1) / 2;
  }

  /// Serve landing check. Centerline, sideline and baseline are IN;
  /// the kitchen line is OUT (a serve touching it is short).
  static bool serviceBoxContains(
      Team receiver, CourtSide side, double x, double y) {
    final (y0, y1) = halfY(receiver, side);
    if (y < y0 || y > y1) return false;
    return receiver == Team.b
        ? x > kitchenLineX(Team.b) && x <= length
        : x >= 0 && x < kitchenLineX(Team.a);
  }
}
