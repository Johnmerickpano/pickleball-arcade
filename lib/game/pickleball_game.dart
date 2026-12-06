import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show ValueNotifier;

import '../app/settings.dart';
import '../app/sfx.dart';
import 'ai_controller.dart';
import 'ball_component.dart';
import 'court_component.dart';
import 'court_geometry.dart';
import 'court_projection.dart';
import 'match_config.dart';
import 'match_referee.dart';
import 'match_snapshot.dart';
import 'player_component.dart';
import 'shot_planner.dart';

class _ArmedShot {
  _ArmedShot(this.type, this.power, this.aim);
  final ShotType type;
  final double power, aim;
  double ttl = 0.25; // forgiveness window: swing early, hit when reachable
}

/// Overlay keys used by the Flutter UI layer.
abstract final class GameOverlays {
  static const hud = 'hud';
  static const controls = 'controls';
  static const gameOver = 'gameOver';
  static const pause = 'pause';
}

class PickleballGame extends FlameGame {
  PickleballGame({required this.config, this.onMatchFinished});

  final MatchConfig config;
  void Function(Team winner)? onMatchFinished;

  /// Guest only: called every frame with this device's input for the network.
  void Function(PlayerInput input)? onLocalInput;

  late final MatchReferee referee = MatchReferee(doubles: config.doubles);
  final CourtProjection projection = CourtProjection();
  late final BallComponent ball;
  late final JoystickComponent joystick;

  final Map<String, PlayerComponent> playersBySeat = {};
  final Map<String, AiController> _ai = {};
  final Map<String, _ArmedShot> _armed = {};
  final Map<String, PlayerInput> _remoteInputs = {};
  final Map<String, PlayerInput> _remoteConsumed = {};

  final ValueNotifier<String?> callout = ValueNotifier(null);
  final ValueNotifier<double> swingCharge = ValueNotifier(0);

  /// Side view or first person; the player can switch at any time.
  final ValueNotifier<ViewMode> viewMode = ValueNotifier(ViewMode.side);

  double _calloutTimer = 0;
  double _pointOverTimer = 0;
  bool _finishedReported = false;
  bool _swingHeld = false;
  double _swingHold = 0;
  double _lastPower = 0.5;
  int _swingSeq = 0, _dinkSeq = 0;

  static const double _fullChargeSeconds = 0.8;

  Iterable<PlayerComponent> get players => playersBySeat.values;
  PlayerComponent? get localPlayer => playersBySeat[config.localSeat];
  bool get isGuest => config.role == NetRole.guest;

  // ------------------------------------------------------------- lifecycle

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    world.add(CourtComponent());
    world.add(NetComponent());

    final kits = config.kits;
    for (final seat in config.seats) {
      final (team, slot) = parseSeat(seat);
      final p = PlayerComponent(
        team: team,
        slot: slot,
        isLocalHuman: seat == config.localSeat,
        kit: kits[seat],
      );
      playersBySeat[seat] = p;
      world.add(p);
      final isAi =
          seat != config.localSeat && !config.remoteSeats.contains(seat);
      if (!isGuest && isAi)
        _ai[seat] = AiController(this, p, config.difficulty);
    }

    ball = BallComponent()
      ..onBounce = _handleBounce
      ..onNet = _handleNet;
    world.add(ball);

    // A little larger than a thumb's reach circle so it's easy to grab;
    // the player can scale it and move it to the right (left-handed).
    final settings = AppSettings.instance;
    final scale = settings.controlSize.value.scale;
    final bgR = 72.0 * scale, knobR = 31.0 * scale;
    joystick = JoystickComponent(
      knob: CircleComponent(
        radius: knobR,
        paint: Paint()..color = const Color(0xE6D7F542),
        children: [
          CircleComponent(
            radius: knobR,
            paint: Paint()
              ..color = const Color(0xFF1B1E33)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          ),
          CircleComponent(
            radius: 6,
            position: Vector2(knobR * 0.45, knobR * 0.45),
            paint: Paint()..color = const Color(0x80FFFFFF),
          ),
        ],
      ),
      background: CircleComponent(
        radius: bgR,
        paint: Paint()..color = const Color(0x401B1E33),
        children: [
          CircleComponent(
            radius: bgR,
            paint: Paint()
              ..color = const Color(0x99FFFFFF)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          ),
          CircleComponent(
            radius: bgR * 0.62,
            position: Vector2.all(bgR * 0.38),
            paint: Paint()
              ..color = const Color(0x33FFFFFF)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          ),
        ],
      ),
      margin: settings.leftHanded.value
          ? const EdgeInsets.only(right: 40, bottom: 30)
          : const EdgeInsets.only(left: 40, bottom: 30),
    );
    camera.viewport.add(joystick);

    if (!isGuest) _setupRally();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    projection.resize(size);
  }

  @override
  void update(double dt) {
    if (_frozen) return;
    final input = _readLocalInput(dt);

    if (isGuest) {
      onLocalInput?.call(input);
      super.update(dt); // ball extrapolates between snapshots
      _tickCallout(dt);
      _followCamera(dt);
      _tickFeedback();
      return;
    }

    final me = localPlayer;
    if (me != null) me.moveInput.setValues(input.mx, input.my);
    _consumeRemoteInputs();
    for (final ai in _ai.values) {
      ai.update(dt);
    }
    _tickArmedShots(dt);
    super.update(dt);
    _tickRally(dt);
    _tickCallout(dt);
    _followCamera(dt);
    _tickFeedback();
  }

  // ------------------------------------------------------------- sound & vibration

  int _seenShots = 0;
  RallyPhase _seenPhase = RallyPhase.awaitingServe;
  List<int> _seenScore = [0, 0];

  /// Plays sounds for what changed since the last frame. Works the same on
  /// the host and on guests (who only see the referee state), so it reads
  /// state rather than hooking the rules code.
  void _tickFeedback() {
    final sfx = Sfx.instance;
    final me = localPlayer;

    // Paddle contact: the referee counts every contact in the rally.
    if (referee.shotIndex < _seenShots) _seenShots = referee.shotIndex;
    if (referee.shotIndex > _seenShots) {
      _seenShots = referee.shotIndex;
      final b = ball.state;
      final speed = math.sqrt(b.vx * b.vx + b.vy * b.vy);
      sfx.play(speed < 14 ? Sound.dink : Sound.hit,
          volume: (0.55 + speed / 40).clamp(0.55, 1.0));
      if (me != null && referee.lastHitter == me.team && me.swingTimer > 0) {
        sfx.vibrate(ms: speed < 14 ? 18 : 35, strength: speed < 14 ? 90 : 200);
      }
    }

    // Rally over: whistle, then the crowd if someone scored.
    final phase = referee.phase;
    if (phase != _seenPhase) {
      final ended = _seenPhase == RallyPhase.inPlay &&
          (phase == RallyPhase.pointOver || phase == RallyPhase.gameOver);
      if (ended) sfx.play(Sound.whistle, volume: 0.7);
      if (phase == RallyPhase.gameOver) {
        final won = me != null && referee.winner == me.team;
        sfx.play(won ? Sound.win : Sound.lose);
        if (won) sfx.vibrate(ms: 120, strength: 255);
      }
      _seenPhase = phase;
    }
    final score = [referee.score[0], referee.score[1]];
    for (final t in Team.values) {
      if (score[t.index] > _seenScore[t.index] &&
          phase != RallyPhase.gameOver) {
        final mine = me != null && t == me.team;
        if (mine) sfx.play(Sound.point, volume: 0.8);
        sfx.play(Sound.cheer, volume: mine ? 0.8 : 0.4);
      }
    }
    _seenScore = score;
  }

  // ------------------------------------------------------------- controls (called by Flutter overlay)

  void swingDown() {
    _swingHeld = true;
    _swingHold = 0;
  }

  void swingUp() {
    if (!_swingHeld) return;
    _swingHeld = false;
    _lastPower =
        (0.25 + 0.75 * (_swingHold / _fullChargeSeconds)).clamp(0.25, 1.0);
    swingCharge.value = 0;
    _swingSeq++;
    if (!isGuest)
      _arm(config.localSeat, ShotType.drive, _lastPower, _stickAim());
  }

  void dinkPressed() {
    _dinkSeq++;
    if (!isGuest) _arm(config.localSeat, ShotType.dink, 0.4, _stickAim());
  }

  void toggleView() {
    viewMode.value = viewMode.value.next;
    projection.mode = viewMode.value;
    _followCamera(0, snap: true);
  }

  // ------------------------------------------------------------- pause

  /// Offline pause: skip all game updates but keep drawing, so the scene
  /// stays visible (and a view switch shows) behind the menu.
  bool _frozen = false;

  /// True while the pause menu is open.
  bool get isPaused => overlays.isActive(GameOverlays.pause);

  /// Opens the pause menu. Offline the match freezes; online the host keeps
  /// simulating for everyone else, so it only covers the screen.
  void pause() {
    if (isPaused || referee.phase == RallyPhase.gameOver) return;
    _swingHeld = false;
    swingCharge.value = 0;
    overlays.add(GameOverlays.pause);
    _frozen = config.role == NetRole.offline;
  }

  void resume() {
    if (!isPaused) return;
    overlays.remove(GameOverlays.pause);
    _frozen = false;
  }

  void restartMatch() {
    overlays.remove(GameOverlays.pause);
    _frozen = false;
    referee.reset();
    _finishedReported = false;
    overlays.remove(GameOverlays.gameOver);
    _setupRally();
  }

  // ------------------------------------------------------------- rules glue

  bool isCurrentServer(PlayerComponent p) =>
      referee.phase == RallyPhase.awaitingServe &&
      p.team == referee.servingTeam &&
      p.slot == referee.serverSlot;

  PlayerComponent? partnerOf(PlayerComponent p) =>
      config.doubles ? playersBySeat[seatKey(p.team, 1 - p.slot)] : null;

  /// Doubles: each player covers the half of the court they are standing in.
  bool isResponsibleFor(PlayerComponent p) {
    final partner = partnerOf(p);
    if (partner == null) return true;
    final b = ball.state;
    final myDist = (p.x - b.x).abs() + (p.y - b.y).abs();
    final theirDist = (partner.x - b.x).abs() + (partner.y - b.y).abs();
    if ((b.y - Court.centerY).abs() < 1.5) return myDist <= theirDist;
    final iAmNear = p.y >= partner.y;
    return iAmNear == (b.y >= Court.centerY);
  }

  void serve(PlayerComponent p, {double power = 0.6, double aim = 0}) {
    if (!isCurrentServer(p)) return;
    final receiving = p.team.other;
    final (y0, y1) = Court.halfY(receiving, referee.serveSide);
    final ty = ((y0 + y1) / 2 + aim * 3.5).clamp(y0 + 0.8, y1 - 0.8);
    final depth = 10.5 + 8.5 * power.clamp(0.0, 1.0);
    final tx = Court.netX + p.team.forward * depth;
    final s = ball.state;
    final v = ShotPlanner.solve(
        x: s.x, y: s.y, z: s.z, tx: tx, ty: ty, flightTime: 1.25);
    p
      ..swing()
      ..lockedForServe = false;
    ball.launch(v);
    referee.onServeHit();
    _say(null);
  }

  /// Returns true if the paddle made contact (legal or faulting).
  bool attemptHit(PlayerComponent p, ShotType type,
      {double power = 0.6, double aim = 0, ShotMiss miss = ShotMiss.none}) {
    if (referee.phase == RallyPhase.awaitingServe) {
      if (!isCurrentServer(p)) return false;
      serve(p, power: power, aim: aim);
      return true;
    }
    if (referee.phase != RallyPhase.inPlay || !ball.live) return false;
    if (referee.lastHitter == p.team) return false; // partner's own shot
    if (!p.canReach(ball.state)) return false;

    p.swing();
    final fault = referee.onPaddleHit(p.team, footInKitchen: p.footInKitchen);
    if (fault != null) {
      _onFault(fault);
      ball.deaden();
      return true;
    }
    ball.launch(ShotPlanner.rallyShot(
      hitter: p.team,
      from: ball.state,
      type: type,
      power: power,
      aim: aim,
      miss: miss,
    ));
    return true;
  }

  void _handleBounce(double x, double y) {
    if (isGuest) return;
    final f = referee.onBounce(x, y);
    if (f != null) _onFault(f);
  }

  void _handleNet() {
    if (isGuest) return;
    final f = referee.onNet();
    if (f != null) _onFault(f);
  }

  void _onFault(Fault f) {
    final winner = referee.lastRallyWinner!;
    final outcome = switch (referee.lastOutcome) {
      RallyOutcome.point => 'Point ${config.teamName(winner)}',
      RallyOutcome.secondServer => 'No point  •  Second server',
      // Only the serving side scores: winning on return just takes the serve.
      RallyOutcome.sideOut =>
        'Side out  •  ${config.teamName(referee.servingTeam)} serve${config.teamName(referee.servingTeam) == 'YOU' ? '' : 's'}',
      null => '',
    };
    _say('${f.label}  •  $outcome', seconds: 1.8);
    _pointOverTimer = 1.8;
  }

  void _setupRally() {
    final serving = referee.servingTeam;
    final receiving = serving.other;
    final side = referee.serveSide;
    final other = side == CourtSide.right ? CourtSide.left : CourtSide.right;

    double behindBaseline(Team t, double ft) =>
        Court.baselineX(t) - t.forward * ft;

    for (final p in players) {
      p.lockedForServe = false;
      p.swingTimer = 0;
      if (p.team == serving) {
        final isServer = p.slot == referee.serverSlot;
        p.placeAt(behindBaseline(serving, isServer ? 1.2 : 0.4),
            Court.halfCenterY(serving, isServer ? side : other));
        p.lockedForServe = isServer;
      } else {
        final isReceiver = p.slot == referee.receiverSlot;
        p.placeAt(
          isReceiver
              ? behindBaseline(receiving, 0.5)
              : Court.kitchenLineX(receiving) - receiving.forward * 1.2,
          Court.halfCenterY(receiving, isReceiver ? side : other),
        );
      }
    }

    final server = playersBySeat[seatKey(serving, referee.serverSlot)]!;
    ball.holdAt(server.x + serving.forward * 1.1, server.y, 2.4);
    for (final ai in _ai.values) {
      ai.onRallySetup();
    }
    _armed.clear();
    _followCamera(0, snap: true);
    _say(server.seat == config.localSeat
        ? '${referee.scoreCall}  •  Your serve: hold SWING, release'
        : referee.scoreCall);
  }

  // ------------------------------------------------------------- per-frame helpers

  PlayerInput _readLocalInput(double dt) {
    if (_swingHeld) {
      _swingHold += dt;
      swingCharge.value = (_swingHold / _fullChargeSeconds).clamp(0.0, 1.0);
    }
    final (mx, my) = _stickMove();
    return PlayerInput(
      mx: mx,
      my: my,
      swingSeq: _swingSeq,
      dinkSeq: _dinkSeq,
      power: _lastPower,
      aim: _stickAim(),
    );
  }

  /// Joystick -> court-space movement. Side view: screen axes are court axes.
  /// First person: stick up runs toward the net, stick right strafes to your
  /// right (+y for team A, -y for team B).
  (double, double) _stickMove() {
    final d = joystick.relativeDelta;
    final me = localPlayer;
    if (!projection.isFirstPerson || me == null) return (d.x, d.y);
    final f = me.team.forward;
    return (-d.y * f, d.x * f);
  }

  /// Joystick -> shot aim toward the +y (positive) or -y sideline.
  double _stickAim() {
    final d = joystick.relativeDelta;
    final me = localPlayer;
    if (!projection.isFirstPerson || me == null) return d.y;
    return d.x * me.team.forward;
  }

  void _followCamera(double dt, {bool snap = false}) {
    final me = localPlayer;
    if (me == null) return;
    projection.follow(me.x, me.y, me.team, dt, snap: snap);
  }

  void _arm(String seat, ShotType type, double power, double aim) {
    final p = playersBySeat[seat];
    if (p == null) return;
    if (attemptHit(p, type, power: power, aim: aim)) return;
    _armed[seat] = _ArmedShot(type, power, aim);
  }

  void _tickArmedShots(double dt) {
    final done = <String>[];
    _armed.forEach((seat, shot) {
      final p = playersBySeat[seat]!;
      if (attemptHit(p, shot.type, power: shot.power, aim: shot.aim)) {
        done.add(seat);
        return;
      }
      shot.ttl -= dt;
      if (shot.ttl <= 0) {
        p.swing(); // whiff
        done.add(seat);
      }
    });
    done.forEach(_armed.remove);
  }

  void _tickRally(double dt) {
    if (referee.phase != RallyPhase.pointOver &&
        referee.phase != RallyPhase.gameOver) return;
    _pointOverTimer -= dt;
    if (_pointOverTimer > 0) return;
    if (referee.phase == RallyPhase.gameOver) {
      if (!_finishedReported) {
        _finishedReported = true;
        overlays.add(GameOverlays.gameOver);
        onMatchFinished?.call(referee.winner!);
      }
      return;
    }
    referee.beginNextRally();
    _setupRally();
  }

  void _say(String? text, {double seconds = 2.5}) {
    callout.value = text;
    _calloutTimer = seconds;
  }

  void _tickCallout(double dt) {
    if (callout.value == null) return;
    _calloutTimer -= dt;
    if (_calloutTimer <= 0 && referee.phase != RallyPhase.awaitingServe)
      callout.value = null;
  }

  // ------------------------------------------------------------- networking hooks (no Firebase here)

  /// Host: a remote player disconnected; the CPU takes over their seat.
  void replaceWithAi(String seat) {
    if (isGuest || _ai.containsKey(seat)) return;
    final p = playersBySeat[seat];
    if (p == null || seat == config.localSeat) return;
    _remoteInputs.remove(seat);
    _remoteConsumed.remove(seat);
    _armed.remove(seat);
    p.moveInput.setZero();
    _ai[seat] = AiController(this, p, config.difficulty)..onRallySetup();
    _say('${config.seatNames[seat] ?? 'A player'} left  •  CPU takes over',
        seconds: 2.5);
  }

  /// Host: latest input from a remote human seat.
  void applyRemoteInput(String seat, PlayerInput input) =>
      _remoteInputs[seat] = input;

  void _consumeRemoteInputs() {
    _remoteInputs.forEach((seat, input) {
      final p = playersBySeat[seat];
      if (p == null) return;
      p.moveInput.setValues(input.mx, input.my);
      final prev = _remoteConsumed[seat] ?? const PlayerInput();
      if (input.swingSeq > prev.swingSeq)
        _arm(seat, ShotType.drive, input.power, input.aim);
      if (input.dinkSeq > prev.dinkSeq)
        _arm(seat, ShotType.dink, 0.4, input.aim);
      _remoteConsumed[seat] = input;
    });
  }

  /// Host: authoritative state for guests.
  MatchSnapshot snapshot() {
    final b = ball.state;
    return MatchSnapshot(
      ball: [b.x, b.y, b.z, b.vx, b.vy, b.vz],
      ballLive: ball.live,
      players: {
        for (final p in players) p.seat: [p.x, p.y, p.swingTimer]
      },
      referee: referee.toJson(),
      callout: callout.value,
    );
  }

  /// Guest: mirror the host.
  void applySnapshot(MatchSnapshot s) {
    if (!isLoaded) return;
    ball.state
      ..x = s.ball[0]
      ..y = s.ball[1]
      ..z = s.ball[2]
      ..vx = s.ball[3]
      ..vy = s.ball[4]
      ..vz = s.ball[5]
      ..rolling = false;
    ball.live = s.ballLive;
    s.players.forEach((seat, v) {
      final p = playersBySeat[seat];
      if (p == null) return;
      p
        ..x = v[0]
        ..y = v[1]
        ..swingTimer = v[2];
    });
    referee.restore(s.referee);
    callout.value = s.callout;
    if (referee.phase == RallyPhase.gameOver && !_finishedReported) {
      _finishedReported = true;
      overlays.add(GameOverlays.gameOver);
      onMatchFinished?.call(referee.winner!);
    }
  }
}
