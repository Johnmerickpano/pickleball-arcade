import 'dart:async';

import '../game/match_snapshot.dart';
import '../game/pickleball_game.dart';
import 'match_link.dart';

/// Host side: simulate locally, publish snapshots, apply guest inputs.
class HostMatchSync {
  HostMatchSync({required this.link, required this.game});

  final HostLink link;
  final PickleballGame game;

  Timer? _timer;
  StreamSubscription<(String, PlayerInput)>? _inputs;
  StreamSubscription<String>? _left;

  void start() {
    _timer = Timer.periodic(link.tick, (_) {
      if (game.isLoaded) link.pushState(game.snapshot());
    });
    _inputs = link.inputs.listen((e) => game.applyRemoteInput(e.$1, e.$2));
    // A player who drops is replaced by the CPU so the match can go on.
    _left = link.seatLeft.listen(game.replaceWithAi);
  }

  Future<void> dispose() async {
    _timer?.cancel();
    await _inputs?.cancel();
    await _left?.cancel();
  }
}

/// Guest side: render host snapshots, send own input (throttled + deduped).
class GuestMatchSync {
  GuestMatchSync({required this.link, required this.game, this.onHostLost});

  final GuestLink link;
  final PickleballGame game;
  final void Function()? onHostLost;

  StreamSubscription<MatchSnapshot>? _state;
  PlayerInput? _lastSent;
  DateTime _lastSentAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _disposed = false;

  void start() {
    _state = link.states.listen(game.applySnapshot);
    game.onLocalInput = _maybeSend;
    link.hostLost.then((_) {
      if (!_disposed) onHostLost?.call();
    });
  }

  void _maybeSend(PlayerInput input) {
    final now = DateTime.now();
    final changed = _lastSent == null || !_lastSent!.sameAs(input);
    final hitPressed = _lastSent != null &&
        (input.swingSeq != _lastSent!.swingSeq ||
            input.dinkSeq != _lastSent!.dinkSeq);
    // Hit presses go out immediately; movement at most once per tick.
    if (!changed) return;
    if (!hitPressed && now.difference(_lastSentAt) < link.tick) return;
    _lastSent = input;
    _lastSentAt = now;
    link.sendInput(input);
  }

  Future<void> dispose() async {
    _disposed = true;
    game.onLocalInput = null;
    await _state?.cancel();
  }
}
