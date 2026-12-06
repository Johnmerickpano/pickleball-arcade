import 'dart:math' as math;

import 'package:flame/components.dart';

import 'ball_physics.dart';
import 'court_geometry.dart';
import 'match_config.dart';
import 'match_referee.dart';
import 'pickleball_game.dart';
import 'player_component.dart';
import 'shot_planner.dart';

/// Drives one PlayerComponent. Obeys the same rules the human does:
/// lets the return and third shot bounce, and never volleys from the kitchen.
class AiController {
  AiController(this.game, this.me, this.difficulty, {math.Random? rng})
      : rng = rng ?? math.Random();

  final PickleballGame game;
  final PlayerComponent me;
  final Difficulty difficulty;
  final math.Random rng;

  double _serveDelay = 1;
  double _replanTimer = 0;
  Vector2? _intercept;
  Vector2 _aimError = Vector2.zero();
  Team? _lastSeenHitter;
  int _lastSeenShot = -1;
  double _hitCooldown = 0;

  /// Seconds left before reacting to the shot just hit at us.
  double _reactTimer = 0;

  // ---- difficulty: how human the CPU is

  /// Fraction of full running speed.
  double get _speedFactor => switch (difficulty) {
        Difficulty.easy => 0.62,
        Difficulty.normal => 0.8,
        Difficulty.hard => 1.0,
      };

  /// How far off it judges where to stand (ft).
  double get _errorFt => switch (difficulty) {
        Difficulty.easy => 2.6,
        Difficulty.normal => 1.3,
        Difficulty.hard => 0.4,
      };

  /// Delay before it starts moving after the opponent hits (s).
  double get _reaction => switch (difficulty) {
        Difficulty.easy => 0.45,
        Difficulty.normal => 0.25,
        Difficulty.hard => 0.08,
      };

  /// Fraction of the full paddle reach it actually uses; a ball further
  /// away than this gets past it.
  double get _reachFactor => switch (difficulty) {
        Difficulty.easy => 0.75,
        Difficulty.normal => 0.9,
        Difficulty.hard => 1.0,
      };

  /// Chance that a shot it hits goes out or into the net.
  double get _missChance => switch (difficulty) {
        Difficulty.easy => 0.25,
        Difficulty.normal => 0.12,
        Difficulty.hard => 0.04,
      };

  void onRallySetup() {
    _serveDelay = 0.8 + rng.nextDouble() * 0.7;
    _intercept = null;
    _lastSeenShot = -1;
    _hitCooldown = 0;
  }

  void update(double dt) {
    final ref = game.referee;
    _hitCooldown = math.max(0.0, _hitCooldown - dt);

    if (ref.phase == RallyPhase.awaitingServe) {
      me.moveInput.setZero();
      if (game.isCurrentServer(me)) {
        _serveDelay -= dt;
        if (_serveDelay <= 0) {
          game.serve(me,
              power: 0.35 + rng.nextDouble() * 0.5,
              aim: rng.nextDouble() * 2 - 1);
        }
      }
      return;
    }
    if (ref.phase != RallyPhase.inPlay) {
      me.moveInput.setZero();
      return;
    }

    // New shot in the air -> re-roll the positioning error.
    if (ref.lastHitter != _lastSeenHitter || ref.shotIndex != _lastSeenShot) {
      _lastSeenHitter = ref.lastHitter;
      _lastSeenShot = ref.shotIndex;
      _aimError = Vector2((rng.nextDouble() * 2 - 1) * _errorFt,
          (rng.nextDouble() * 2 - 1) * _errorFt);
      _replanTimer = 0;
      _reactTimer = _reaction * (0.7 + rng.nextDouble() * 0.6);
    }

    final incoming = ref.lastHitter != null && ref.lastHitter != me.team;
    Vector2 goal;
    if (incoming && _reactTimer > 0) {
      // Still reading the shot: keep drifting where it was going.
      _reactTimer -= dt;
      return;
    }
    if (incoming && game.isResponsibleFor(me)) {
      _replanTimer -= dt;
      if (_intercept == null || _replanTimer <= 0) {
        _intercept = _planIntercept();
        _replanTimer = 0.12;
      }
      goal =
          _intercept! + _aimError * (difficulty == Difficulty.easy ? 0.8 : 0.5);
      if (_hitCooldown == 0 &&
          me.canReach(game.ball.state) &&
          _withinMyReach() &&
          _hitAllowed()) {
        _hit();
      }
    } else {
      _intercept = null;
      goal = _homePosition();
    }
    _moveToward(goal);
  }

  bool _withinMyReach() {
    final b = game.ball.state;
    final dx = b.x - me.x, dy = b.y - me.y;
    final r = PlayerComponent.reach * _reachFactor;
    return dx * dx + dy * dy <= r * r;
  }

  bool _hitAllowed() {
    final ref = game.referee;
    final volley = ref.bouncesSinceHit == 0;
    if (!volley) return true;
    if (!ref.volleyAllowed) return false; // two-bounce rule
    if (me.footInKitchen) return false; // never volley from the kitchen
    // Smarter AIs leave balls that are clearly going out.
    if (difficulty != Difficulty.easy) {
      final pred = TrajectoryPredictor.predict(game.ball.state, horizon: 1.5);
      final land = pred.where((s) => s.bounces >= 1).firstOrNull;
      if (land != null &&
          !Court.inBounds(land.x, land.y) &&
          game.ball.state.z > 2.5) return false;
    }
    return true;
  }

  Vector2 _planIntercept() {
    final ref = game.referee;
    final samples = TrajectoryPredictor.predict(game.ball.state);
    final f = me.team.forward;
    TrajectorySample? fallback;
    for (final s in samples) {
      if (Court.sideOf(s.x) != me.team) continue;
      if (s.bounces >= 2) break;
      final mustBounce = !ref.volleyAllowed;
      if (mustBounce && s.bounces == 0) continue;
      if (s.bounces == 0 && Court.footInKitchen(me.team, s.x - f * 1.0))
        continue;
      if (s.z < 0.4 || s.z > 5.0) continue;
      fallback ??= s;
      final dist = math
          .sqrt(math.pow(s.x - f * 1.0 - me.x, 2) + math.pow(s.y - me.y, 2));
      final timeNeeded = math.max(0.0, dist - PlayerComponent.reach * 0.6) /
          (me.speed * _speedFactor);
      if (timeNeeded <= s.t) return Vector2(s.x - f * 1.0, s.y);
    }
    if (fallback != null) return Vector2(fallback.x - f * 1.0, fallback.y);
    final last = samples.isNotEmpty ? samples.last : null;
    return last == null
        ? Vector2(me.x, me.y)
        : Vector2(last.x - f * 1.5, last.y);
  }

  void _hit() {
    final ball = game.ball.state;
    final nearNet = (me.x - Court.netX).abs() < 9.5;
    final opponentsUp = game.players
        .where((p) => p.team != me.team)
        .every((p) => (p.x - Court.netX).abs() < 10);
    ShotType type;
    var power = 0.45 + rng.nextDouble() * 0.4;
    if (difficulty == Difficulty.hard) power += 0.1;
    if (difficulty == Difficulty.easy) power -= 0.15;
    if (nearNet && ball.z < 2.4 && rng.nextDouble() < 0.7) {
      type = ShotType.dink;
      power = rng.nextDouble();
    } else if (opponentsUp && rng.nextDouble() < 0.12) {
      type = ShotType.lob;
    } else {
      type = ShotType.drive;
    }
    // Easier CPUs aim closer to the middle.
    final aimRange = difficulty == Difficulty.easy ? 0.45 : 1.0;
    final aim = (rng.nextDouble() * 2 - 1) * aimRange;
    var miss = ShotMiss.none;
    if (rng.nextDouble() < _missChance) {
      final r = rng.nextDouble();
      miss = r < 0.4
          ? ShotMiss.long
          : r < 0.75
              ? ShotMiss.wide
              : ShotMiss.net;
    }
    if (game.attemptHit(me, type,
        power: power.clamp(0.0, 1.0), aim: aim, miss: miss)) {
      _hitCooldown = 0.3;
    }
  }

  Vector2 _homePosition() {
    final ref = game.referee;
    final f = me.team.forward;
    final servedThisRally = ref.servingTeam == me.team;
    final stayBack = servedThisRally && ref.shotIndex < 3;
    final x = stayBack
        ? Court.baselineX(me.team) + f * 1.5
        : Court.kitchenLineX(me.team) - f * 1.2;

    double y;
    final partner = game.partnerOf(me);
    if (partner == null) {
      y = Court.centerY * 0.5 + game.ball.state.y.clamp(2.0, 18.0) * 0.5;
    } else {
      final iAmNear = me.y >= partner.y;
      y = iAmNear ? 15 : 5;
    }
    return Vector2(x, y);
  }

  void _moveToward(Vector2 goal) {
    final d = goal - Vector2(me.x, me.y);
    final len = d.length;
    if (len < 0.25) {
      me.moveInput.setZero();
      return;
    }
    final mag = math.min(1.0, len / 1.5) * _speedFactor;
    me.moveInput.setFrom(d.normalized()..scale(mag));
  }
}
