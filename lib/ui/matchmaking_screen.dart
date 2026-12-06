import 'dart:async';

import 'package:flutter/material.dart';

import '../game/match_config.dart';
import '../network/app_services.dart';
import '../network/room_service.dart';
import 'arcade_theme.dart';
import 'lobby_screen.dart' show friendlyOnlineError;
import 'multiplayer_widgets.dart';
import 'online_launch.dart';

enum _Phase { searching, hosting, joined, failed }

/// Quick match: join the oldest open public room in this mode, or open one
/// and wait. A full room starts by itself; the host may start early with the
/// CPU filling the empty seats.
class MatchmakingScreen extends StatefulWidget {
  const MatchmakingScreen({super.key, required this.mode});
  final MatchMode mode;

  @override
  State<MatchmakingScreen> createState() => _MatchmakingScreenState();
}

class _MatchmakingScreenState extends State<MatchmakingScreen> {
  final _services = AppServices.instance;

  _Phase _phase = _Phase.searching;
  String? _error;
  String? _code, _seat;
  int _createdAt = 0;
  RoomInfo? _room;
  StreamSubscription<RoomInfo>? _sub;
  Timer? _fold, _clock;
  int _waited = 0;
  bool _launched = false;

  /// Bumped whenever we abandon a search, so late async results are ignored.
  int _gen = 0;

  RoomService get _rooms => _services.rooms;
  int get _seatCount => seatOrderFor(widget.mode).length;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _waited++);
    });
    _search();
  }

  Future<void> _search() async {
    final gen = ++_gen;
    setState(() {
      _phase = _Phase.searching;
      _error = null;
      _room = null;
    });
    try {
      final uid = await _services.auth.ensureSignedIn();
      final name = _services.playerName;
      final found = await _services.matchmaking.tryJoin(
          mode: widget.mode, uid: uid, name: name, kit: _services.playerKit);
      if (gen != _gen || !mounted) {
        if (found != null) await _rooms.leave(found.$1, seat: found.$2);
        return;
      }
      if (found != null) {
        _becomeGuest(found.$1, found.$2);
        return;
      }
      final (code, created) = await _services.matchmaking.openRoom(
          mode: widget.mode, uid: uid, name: name, kit: _services.playerKit);
      if (gen != _gen || !mounted) {
        await _services.matchmaking.unlist(widget.mode, code);
        await _rooms.leave(code, isHost: true);
        return;
      }
      _becomeHost(code, created);
    } catch (e) {
      if (gen == _gen && mounted) {
        setState(() {
          _phase = _Phase.failed;
          _error = friendlyOnlineError(e);
        });
      }
    }
  }

  void _becomeGuest(String code, String seat) {
    _code = code;
    _seat = seat;
    setState(() => _phase = _Phase.joined);
    _sub?.cancel();
    _sub = _rooms.watchRoom(code).listen((room) {
      if (!mounted || _launched) return;
      setState(() => _room = room);
      if (room.playing) {
        _launch(room, isHost: false);
      } else if (room.status == 'closed') {
        // The host gave up before starting: go back to searching.
        _sub?.cancel();
        _code = null;
        _seat = null;
        _search();
      }
    });
  }

  void _becomeHost(String code, int createdAt) {
    _code = code;
    _seat = 'a0';
    _createdAt = createdAt;
    setState(() => _phase = _Phase.hosting);
    _sub?.cancel();
    _sub = _rooms.watchRoom(code).listen((room) {
      if (!mounted || _launched) return;
      setState(() => _room = room);
      if (room.seats.length >= _seatCount) _startNow();
    });
    // If someone else opened a room just before us, fold into theirs rather
    // than both of us waiting alone.
    _fold?.cancel();
    _fold = Timer.periodic(const Duration(seconds: 4), (_) => _tryFold());
  }

  Future<void> _tryFold() async {
    if (_phase != _Phase.hosting || _launched) return;
    if ((_room?.seats.length ?? 1) > 1) return; // someone joined us; stay
    final uid = _services.auth.uid;
    if (uid == null) return;
    final gen = _gen;
    final found = await _services.matchmaking.tryJoin(
        mode: widget.mode,
        uid: uid,
        name: _services.playerName,
        kit: _services.playerKit,
        olderThan: _createdAt);
    if (found == null) return;
    if (gen != _gen || !mounted || _phase != _Phase.hosting) {
      await _rooms.leave(found.$1, seat: found.$2);
      return;
    }
    _fold?.cancel();
    final old = _code!;
    await _services.matchmaking.unlist(widget.mode, old);
    await _rooms.leave(old, isHost: true);
    _becomeGuest(found.$1, found.$2);
  }

  Future<void> _startNow() async {
    if (_launched || _phase != _Phase.hosting) return;
    final room = _room;
    if (room == null) return;
    _fold?.cancel();
    try {
      await _services.matchmaking.unlist(widget.mode, room.code);
      await _rooms.startMatch(room.code);
      if (mounted) _launch(room, isHost: true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyOnlineError(e));
    }
  }

  void _launch(RoomInfo room, {required bool isHost}) {
    if (_launched) return;
    _launched = true;
    _sub?.cancel();
    _fold?.cancel();
    launchOnlineMatch(context, room: room, seat: _seat!, isHost: isHost);
  }

  @override
  void dispose() {
    _gen++;
    _sub?.cancel();
    _fold?.cancel();
    _clock?.cancel();
    final code = _code;
    if (!_launched && code != null) {
      if (_phase == _Phase.hosting) {
        _services.matchmaking.unlist(widget.mode, code);
        _rooms.leave(code, isHost: true);
      } else {
        _rooms.leave(code, seat: _seat);
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.mode == MatchMode.doubles ? '2 V 2' : '1 V 1';
    final filled = _room?.seats.length ?? 1;
    final status = switch (_phase) {
      _Phase.searching => 'FINDING A MATCH…',
      _Phase.hosting => 'WAITING FOR PLAYERS  $filled / $_seatCount',
      _Phase.joined => 'MATCH FOUND  •  STARTING SOON',
      _Phase.failed => 'COULD NOT FIND A MATCH',
    };
    final waited =
        '${_waited ~/ 60}:${(_waited % 60).toString().padLeft(2, '0')}';

    return Scaffold(
      body: ArcadeBackground(
        child: SafeArea(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArcadeTopBar(
              title: 'QUICK MATCH · $label',
              trailing:
                  Text(waited, style: Arcade.label(16, color: Arcade.muted)),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Row(children: [
                  SizedBox(
                    width: 240,
                    child: ArcadePanel(
                      title: 'MATCHMAKING',
                      accent: Arcade.teal,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_phase == _Phase.failed)
                              Text(status,
                                  textAlign: TextAlign.center,
                                  style: Arcade.label(13, color: Arcade.coral))
                            else
                              WaitingLabel(status),
                            const SizedBox(height: 10),
                            Text(
                              _phase == _Phase.hosting
                                  ? 'Others searching for $label will join you. Start now to let the CPU fill empty seats.'
                                  : 'Looking for players searching for $label.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Arcade.muted, fontSize: 12),
                            ),
                            const SizedBox(height: 12),
                            if (_phase == _Phase.hosting)
                              ArcadeButton(
                                label: 'START NOW',
                                subtitle:
                                    'CPU fills ${_seatCount - filled} seat${_seatCount - filled == 1 ? '' : 's'}',
                                icon: Icons.play_arrow_rounded,
                                onPressed: _startNow,
                              ),
                            if (_phase == _Phase.failed)
                              ArcadeButton(
                                  label: 'TRY AGAIN',
                                  icon: Icons.refresh_rounded,
                                  onPressed: _search),
                          ]),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SeatLineup(
                      mode: widget.mode,
                      names: _room?.seats.map((k, v) => MapEntry(k, v.name)) ??
                          {'a0': _services.playerName},
                      kits: _room == null
                          ? {'a0': _services.playerKit}
                          : {
                              for (final e in _room!.seats.entries)
                                if (e.value.kit != null) e.key: e.value.kit!,
                            },
                      localSeat: _seat ?? 'a0',
                      emptyLabel: 'SEARCHING',
                    ),
                  ),
                ]),
              ),
            ),
            if (_error != null) ErrorBanner(_error!),
          ]),
        ),
      ),
    );
  }
}
