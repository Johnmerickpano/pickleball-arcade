/// Plain, JSON-friendly sync models. The network layer serializes these;
/// the game layer produces/consumes them without knowing about Firebase.
library;

class PlayerInput {
  const PlayerInput({
    this.mx = 0,
    this.my = 0,
    this.swingSeq = 0,
    this.dinkSeq = 0,
    this.power = 0.5,
    this.aim = 0,
  });

  /// Joystick vector, -1..1.
  final double mx, my;

  /// Monotonic counters: a hit request is an increase, which survives lossy sync.
  final int swingSeq, dinkSeq;
  final double power, aim;

  Map<String, Object?> toJson() => {
        'mx': _r(mx),
        'my': _r(my),
        'sw': swingSeq,
        'dk': dinkSeq,
        'p': _r(power),
        'a': _r(aim),
      };

  factory PlayerInput.fromJson(Map<Object?, Object?> j) => PlayerInput(
        mx: (j['mx'] as num? ?? 0).toDouble(),
        my: (j['my'] as num? ?? 0).toDouble(),
        swingSeq: (j['sw'] as num? ?? 0).toInt(),
        dinkSeq: (j['dk'] as num? ?? 0).toInt(),
        power: (j['p'] as num? ?? 0.5).toDouble(),
        aim: (j['a'] as num? ?? 0).toDouble(),
      );

  bool sameAs(PlayerInput o) =>
      (mx - o.mx).abs() < 0.05 &&
      (my - o.my).abs() < 0.05 &&
      swingSeq == o.swingSeq &&
      dinkSeq == o.dinkSeq;
}

class MatchSnapshot {
  const MatchSnapshot({
    required this.ball,
    required this.ballLive,
    required this.players,
    required this.referee,
    this.callout,
  });

  /// [x, y, z, vx, vy, vz]
  final List<double> ball;
  final bool ballLive;

  /// seat -> [x, y, swingTimer]
  final Map<String, List<double>> players;
  final Map<String, Object?> referee;
  final String? callout;

  Map<String, Object?> toJson() => {
        'b': ball.map(_r).toList(),
        'bl': ballLive,
        'p': players.map((k, v) => MapEntry(k, v.map(_r).toList())),
        'r': referee,
        if (callout != null) 'c': callout,
      };

  factory MatchSnapshot.fromJson(Map<Object?, Object?> j) => MatchSnapshot(
        ball: (j['b'] as List).map((e) => (e as num).toDouble()).toList(),
        ballLive: j['bl'] as bool? ?? false,
        players: (j['p'] as Map).map((k, v) => MapEntry(k as String,
            (v as List).map((e) => (e as num).toDouble()).toList())),
        referee: (j['r'] as Map).cast<String, Object?>(),
        callout: j['c'] as String?,
      );
}

double _r(double v) => (v * 100).roundToDouble() / 100;
