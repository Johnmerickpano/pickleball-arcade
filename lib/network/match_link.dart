import 'dart:async';

import '../game/match_snapshot.dart';
import 'room_service.dart';

/// How a host's match reaches its guests. The game sync code
/// (match_sync.dart) only talks to these, so the same match can run over
/// Firebase (internet) or a local hotspot (LAN).
abstract class HostLink {
  /// How often the host publishes a snapshot.
  Duration get tick;

  void pushState(MatchSnapshot s);

  /// (seat, input) from each remote player.
  Stream<(String, PlayerInput)> get inputs;

  /// Seats whose player disconnected mid-match.
  Stream<String> get seatLeft;

  Future<void> close();
}

abstract class GuestLink {
  Duration get tick;

  Stream<MatchSnapshot> get states;

  void sendInput(PlayerInput input);

  /// Fires once if the host disappears.
  Future<void> get hostLost;

  Future<void> close();
}

/// A match in progress over some link: what the game screen needs to run it,
/// leave it, and decide whether it counts for the leaderboard.
class MatchSession {
  const MatchSession(
      {this.host, this.guest, required this.ranked, required this.leave});

  final HostLink? host;
  final GuestLink? guest;

  /// Online matches count for the leaderboard; local hotspot ones never do.
  final bool ranked;

  /// Called once when the game screen closes.
  final Future<void> Function() leave;
}

// ------------------------------------------------------------------ Firebase

class FirebaseHostLink implements HostLink {
  FirebaseHostLink(this.rooms, this.code, {required Set<String> remoteSeats}) {
    _room = rooms.watchRoom(code).listen((room) {
      for (final seat in remoteSeats) {
        if (!room.seats.containsKey(seat) && _gone.add(seat)) _left.add(seat);
      }
    });
  }

  final RoomService rooms;
  final String code;
  final _left = StreamController<String>.broadcast();
  final _gone = <String>{};
  StreamSubscription<RoomInfo>? _room;

  /// ~15 Hz keeps a 4-player room far under the RTDB free-tier bandwidth.
  @override
  Duration get tick => const Duration(milliseconds: 66);

  @override
  void pushState(MatchSnapshot s) => rooms.pushState(code, s);

  @override
  Stream<(String, PlayerInput)> get inputs => rooms.watchInputs(code);

  @override
  Stream<String> get seatLeft => _left.stream;

  @override
  Future<void> close() async {
    await _room?.cancel();
    await _left.close();
  }
}

class FirebaseGuestLink implements GuestLink {
  FirebaseGuestLink(this.rooms, this.code, this.seat) {
    _room = rooms.watchRoom(code).listen((room) {
      if (room.status == 'closed' && !_lost.isCompleted) _lost.complete();
    });
  }

  final RoomService rooms;
  final String code, seat;
  final _lost = Completer<void>();
  StreamSubscription<RoomInfo>? _room;

  @override
  Duration get tick => const Duration(milliseconds: 66);

  @override
  Stream<MatchSnapshot> get states => rooms.watchState(code);

  @override
  void sendInput(PlayerInput input) => rooms.sendInput(code, seat, input);

  @override
  Future<void> get hostLost => _lost.future;

  @override
  Future<void> close() async => _room?.cancel();
}
