import 'package:flutter/foundation.dart';

import 'court_geometry.dart';

enum RallyPhase { awaitingServe, inPlay, pointOver, gameOver }

enum FaultType {
  net,
  out,
  serviceBox,
  kitchenVolley,
  twoBounce,
  doubleBounce,
  doubleHit
}

enum RallyOutcome { point, secondServer, sideOut }

class Fault {
  const Fault(this.against, this.type);
  final Team against;
  final FaultType type;

  String get label => switch (type) {
        FaultType.net => 'Net!',
        FaultType.out => 'Out!',
        FaultType.serviceBox => 'Serve missed the box',
        FaultType.kitchenVolley => 'Kitchen volley!',
        FaultType.twoBounce => 'Two-bounce rule!',
        FaultType.doubleBounce => 'Double bounce',
        FaultType.doubleHit => 'Double hit',
      };
}

/// Strict, engine-agnostic referee. The game reports physical events
/// (serve hit, paddle hit, bounce, net) and the referee decides faults and
/// keeps side-out score. It never moves anything itself.
class MatchReferee extends ChangeNotifier {
  MatchReferee({
    required this.doubles,
    this.targetScore = 11,
    this.winBy = 2,
    Team firstServingTeam = Team.a,
  }) {
    _startGame(firstServingTeam);
  }

  final bool doubles;
  final int targetScore;
  final int winBy;

  final List<int> score = [0, 0];
  late Team servingTeam;

  /// 1st or 2nd server (doubles). Games start at "0-0-2".
  late int serverNumber;

  /// Which slot (0/1) of each team currently stands on its RIGHT half (doubles).
  final List<int> rightSlot = [0, 0];

  /// Slot of the player currently serving.
  late int serverSlot;

  RallyPhase phase = RallyPhase.awaitingServe;

  /// Number of paddle contacts in this rally; the serve is contact #1.
  int shotIndex = 0;
  Team? lastHitter;
  int bouncesSinceHit = 0;

  Fault? lastFault;
  Team? lastRallyWinner;
  RallyOutcome? lastOutcome;
  Team? winner;

  // ---------------------------------------------------------------- queries

  Team get receivingTeam => servingTeam.other;
  int scoreOf(Team t) => score[t.index];

  CourtSide sideOfSlot(Team t, int slot) =>
      rightSlot[t.index] == slot ? CourtSide.right : CourtSide.left;

  int slotOnSide(Team t, CourtSide s) =>
      s == CourtSide.right ? rightSlot[t.index] : 1 - rightSlot[t.index];

  /// Half the server stands in. Singles: even score -> right.
  CourtSide get serveSide => doubles
      ? sideOfSlot(servingTeam, serverSlot)
      : (scoreOf(servingTeam).isEven ? CourtSide.right : CourtSide.left);

  int get receiverSlot => doubles ? slotOnSide(receivingTeam, serveSide) : 0;

  /// Two-bounce rule: contacts #2 (return) and #3 (third shot) must be
  /// off a bounce, so the NEXT contact may be a volley only once 3 are done.
  bool get volleyAllowed => shotIndex >= 3;

  String get scoreCall {
    final s = scoreOf(servingTeam), r = scoreOf(receivingTeam);
    return doubles ? '$s-$r-$serverNumber' : '$s-$r';
  }

  // ---------------------------------------------------------------- events

  void onServeHit() {
    if (phase != RallyPhase.awaitingServe) return;
    phase = RallyPhase.inPlay;
    shotIndex = 1;
    lastHitter = servingTeam;
    bouncesSinceHit = 0;
    notifyListeners();
  }

  Fault? onPaddleHit(Team hitter, {required bool footInKitchen}) {
    if (phase != RallyPhase.inPlay) return null;
    if (hitter == lastHitter) return _fault(Fault(hitter, FaultType.doubleHit));
    final volley = bouncesSinceHit == 0;
    if (volley && !volleyAllowed)
      return _fault(Fault(hitter, FaultType.twoBounce));
    if (volley && footInKitchen)
      return _fault(Fault(hitter, FaultType.kitchenVolley));
    shotIndex++;
    lastHitter = hitter;
    bouncesSinceHit = 0;
    notifyListeners();
    return null;
  }

  Fault? onBounce(double x, double y) {
    if (phase != RallyPhase.inPlay || lastHitter == null) return null;
    bouncesSinceHit++;
    final side = Court.sideOf(x);
    if (bouncesSinceHit == 1) {
      if (side == lastHitter) return _fault(Fault(lastHitter!, FaultType.net));
      if (shotIndex == 1) {
        return Court.serviceBoxContains(receivingTeam, serveSide, x, y)
            ? null
            : _fault(Fault(servingTeam, FaultType.serviceBox));
      }
      if (!Court.inBounds(x, y))
        return _fault(Fault(lastHitter!, FaultType.out));
      return null;
    }
    return _fault(Fault(side, FaultType.doubleBounce));
  }

  Fault? onNet() {
    if (phase != RallyPhase.inPlay || lastHitter == null) return null;
    return _fault(Fault(lastHitter!, FaultType.net));
  }

  void beginNextRally() {
    if (phase != RallyPhase.pointOver) return;
    _resetRally();
    phase = RallyPhase.awaitingServe;
    notifyListeners();
  }

  void reset({Team firstServingTeam = Team.a}) {
    _startGame(firstServingTeam);
    notifyListeners();
  }

  // ---------------------------------------------------------------- internals

  void _startGame(Team first) {
    score[0] = 0;
    score[1] = 0;
    rightSlot[0] = 0;
    rightSlot[1] = 0;
    servingTeam = first;
    serverNumber = doubles ? 2 : 1;
    serverSlot = rightSlot[first.index];
    winner = null;
    lastFault = null;
    lastOutcome = null;
    lastRallyWinner = null;
    _resetRally();
    phase = RallyPhase.awaitingServe;
  }

  void _resetRally() {
    shotIndex = 0;
    lastHitter = null;
    bouncesSinceHit = 0;
  }

  Fault _fault(Fault f) {
    lastFault = f;
    final rallyWinner = f.against.other;
    lastRallyWinner = rallyWinner;
    _award(rallyWinner);
    notifyListeners();
    return f;
  }

  void _award(Team rallyWinner) {
    if (rallyWinner == servingTeam) {
      score[rallyWinner.index]++;
      lastOutcome = RallyOutcome.point;
      if (doubles) {
        // Server and partner swap halves; same server continues.
        rightSlot[rallyWinner.index] = 1 - rightSlot[rallyWinner.index];
      }
      final a = score[0], b = score[1];
      if ((a >= targetScore || b >= targetScore) && (a - b).abs() >= winBy) {
        winner = a > b ? Team.a : Team.b;
        phase = RallyPhase.gameOver;
        return;
      }
    } else if (doubles && serverNumber == 1) {
      serverNumber = 2;
      serverSlot = 1 - serverSlot;
      lastOutcome = RallyOutcome.secondServer;
    } else {
      servingTeam = servingTeam.other;
      serverNumber = 1;
      serverSlot = rightSlot[servingTeam.index];
      lastOutcome = RallyOutcome.sideOut;
    }
    phase = RallyPhase.pointOver;
  }

  // ---------------------------------------------------------------- sync

  Map<String, Object?> toJson() => {
        's': [score[0], score[1]],
        'st': servingTeam.index,
        'sn': serverNumber,
        'ss': serverSlot,
        'rs': [rightSlot[0], rightSlot[1]],
        'ph': phase.index,
        'si': shotIndex,
        'lh': lastHitter?.index,
        'bh': bouncesSinceHit,
        'w': winner?.index,
      };

  void restore(Map<Object?, Object?> j) {
    final s = (j['s'] as List).cast<num>();
    score[0] = s[0].toInt();
    score[1] = s[1].toInt();
    servingTeam = Team.values[(j['st'] as num).toInt()];
    serverNumber = (j['sn'] as num).toInt();
    serverSlot = (j['ss'] as num).toInt();
    final rs = (j['rs'] as List).cast<num>();
    rightSlot[0] = rs[0].toInt();
    rightSlot[1] = rs[1].toInt();
    phase = RallyPhase.values[(j['ph'] as num).toInt()];
    shotIndex = (j['si'] as num).toInt();
    final lh = j['lh'] as num?;
    lastHitter = lh == null ? null : Team.values[lh.toInt()];
    bouncesSinceHit = (j['bh'] as num).toInt();
    final w = j['w'] as num?;
    winner = w == null ? null : Team.values[w.toInt()];
    notifyListeners();
  }
}
