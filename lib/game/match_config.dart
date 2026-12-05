import 'court_geometry.dart';

enum MatchMode { singles, doubles }

enum Difficulty { easy, normal, hard }

enum NetRole { offline, host, guest }

/// Order seats are handed out in: the host's team first, then alternating.
List<String> seatOrderFor(MatchMode m) => m == MatchMode.doubles
    ? const ['a0', 'b0', 'a1', 'b1']
    : const ['a0', 'b0'];

class MatchConfig {
  const MatchConfig({
    this.mode = MatchMode.singles,
    this.difficulty = Difficulty.normal,
    this.role = NetRole.offline,
    this.localSeat = 'a0',
    this.remoteSeats = const {},
    this.seatNames = const {},
  });

  final MatchMode mode;
  final Difficulty difficulty;
  final NetRole role;

  /// Seat controlled by this device ("a0", "b1", ...).
  final String localSeat;

  /// Seats driven by other humans over the network (host only).
  /// Any seat that is neither local nor remote is played by the AI.
  final Set<String> remoteSeats;

  final Map<String, String> seatNames;

  bool get doubles => mode == MatchMode.doubles;

  List<String> get seats =>
      doubles ? const ['a0', 'a1', 'b0', 'b1'] : const ['a0', 'b0'];

  Team get localTeam => parseSeat(localSeat).$1;

  String teamName(Team t) {
    if (t == localTeam && role == NetRole.offline) return 'YOU';
    final names = seats
        .where((s) => parseSeat(s).$1 == t)
        .map((s) => seatNames[s])
        .whereType<String>()
        .toList();
    if (names.isNotEmpty) return names.join(' / ');
    return t == localTeam ? 'YOU' : 'CPU';
  }
}
