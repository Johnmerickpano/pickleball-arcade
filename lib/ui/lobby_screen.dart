import 'dart:async';

import 'package:flutter/material.dart';

import '../game/match_config.dart';
import '../network/app_services.dart';
import '../network/room_service.dart';
import 'arcade_theme.dart';
import 'multiplayer_widgets.dart';
import 'online_launch.dart';

/// Private online room: create one and share its code, or join with a code.
/// The host may start with empty seats; the CPU fills them.
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, this.mode = MatchMode.singles});
  final MatchMode mode;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final _services = AppServices.instance;
  final _codeField = TextEditingController();

  late MatchMode _mode = widget.mode;
  String? _code;
  String? _seat;
  bool _isHost = false;
  bool _busy = false;
  bool _launched = false;
  String? _error;
  RoomInfo? _room;
  StreamSubscription<RoomInfo>? _sub;

  RoomService get _rooms => _services.rooms;

  Future<void> _run(Future<void> Function() body) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await body();
    } catch (e) {
      if (mounted) setState(() => _error = friendlyOnlineError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() => _run(() async {
        final uid = await _services.auth.ensureSignedIn();
        final code = await _rooms.createRoom(
            uid: uid,
            name: _services.playerName,
            kit: _services.playerKit,
            mode: _mode);
        _isHost = true;
        _seat = 'a0';
        _watch(code);
      });

  Future<void> _join() => _run(() async {
        final uid = await _services.auth.ensureSignedIn();
        final code = _codeField.text.trim().toUpperCase();
        if (!RegExp(r'^[A-Z0-9]{5}$').hasMatch(code)) {
          throw const FormatException('Enter the 5-character room code.');
        }
        _seat = await _rooms.joinRoom(
            code: code,
            uid: uid,
            name: _services.playerName,
            kit: _services.playerKit);
        _isHost = false;
        _watch(code);
      });

  void _watch(String code) {
    _code = code;
    _sub?.cancel();
    _sub = _rooms.watchRoom(code).listen((room) {
      if (!mounted) return;
      setState(() {
        _room = room;
        _mode = room.mode;
      });
      if (room.status == 'closed' && !_isHost) {
        setState(() => _error = 'The host closed the room.');
      }
      if (room.playing && !_isHost) _launch(room);
    });
  }

  Future<void> _start() => _run(() async {
        await _rooms.startMatch(_code!);
        _launch(_room!);
      });

  void _launch(RoomInfo room) {
    if (_launched) return;
    _launched = true;
    _sub?.cancel();
    launchOnlineMatch(context, room: room, seat: _seat!, isHost: _isHost);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _codeField.dispose();
    if (!_launched && _code != null) {
      _rooms.leave(_code!, seat: _seat, isHost: _isHost);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title =
        'PRIVATE ROOM · ${_mode == MatchMode.doubles ? '2 V 2' : '1 V 1'}';
    return Scaffold(
      body: ArcadeBackground(
        child: SafeArea(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArcadeTopBar(title: title),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: _code == null ? _entry() : _roomView(),
              ),
            ),
            if (_error != null) ErrorBanner(_error!),
          ]),
        ),
      ),
    );
  }

  /// Before joining: host a room, or join one with a code.
  Widget _entry() {
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        child: ArcadePanel(
          title: 'HOST',
          accent: Arcade.lime,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ModePicker(
                value: _mode,
                onChanged: _busy ? null : (m) => setState(() => _mode = m)),
            const SizedBox(height: 8),
            const Text(
                'Make a room and share its code. Empty seats are played by the CPU.',
                style: TextStyle(color: Arcade.muted, fontSize: 12)),
            const SizedBox(height: 10),
            ArcadeButton(
              label: 'CREATE ROOM',
              icon: Icons.add_circle_outline_rounded,
              onPressed: _busy ? null : _create,
            ),
          ]),
        ),
      ),
      const SizedBox(width: 18),
      Expanded(
        child: ArcadePanel(
          title: 'JOIN',
          accent: Arcade.teal,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _codeField,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: Arcade.label(20, spacing: 6),
              decoration: const InputDecoration(labelText: 'ROOM CODE'),
            ),
            const SizedBox(height: 12),
            ArcadeButton(
              label: 'JOIN ROOM',
              icon: Icons.login_rounded,
              color: Arcade.teal,
              onPressed: _busy ? null : _join,
            ),
          ]),
        ),
      ),
    ]);
  }

  /// In a room: the code, who is in which seat, and start / waiting.
  Widget _roomView() {
    return Row(children: [
      SizedBox(
        width: 220,
        child: ArcadePanel(
          title: 'ROOM CODE',
          accent: Arcade.lime,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SelectableText(_code!,
                textAlign: TextAlign.center,
                style: Arcade.label(34, color: Arcade.lime, spacing: 8)),
            const SizedBox(height: 6),
            const Text('Share this code with your friends.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Arcade.muted, fontSize: 12)),
            const SizedBox(height: 14),
            if (_isHost)
              ArcadeButton(
                label: 'START MATCH',
                subtitle: 'CPU fills empty seats',
                icon: Icons.play_arrow_rounded,
                onPressed: _busy || _room == null ? null : _start,
              )
            else
              const WaitingLabel('WAITING FOR HOST'),
          ]),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: SeatLineup(
          mode: _mode,
          names: _room?.seats.map((k, v) => MapEntry(k, v.name)) ?? const {},
          kits: {
            for (final e
                in (_room?.seats ?? const <String, SeatInfo>{}).entries)
              if (e.value.kit != null) e.key: e.value.kit!,
          },
          localSeat: _seat,
          emptyLabel: _isHost ? 'CPU' : 'OPEN',
        ),
      ),
    ]);
  }
}

/// Turns online errors into short messages a player can act on.
String friendlyOnlineError(Object e) {
  final s = '$e';
  if (e is FormatException) return e.message;
  if (s.contains('not found'))
    return 'No room with that code. Check it and try again.';
  if (s.contains('already started')) return 'That match has already started.';
  if (s.contains('full')) return 'That room is full.';
  if (s.contains('permission-denied'))
    return 'The server refused that request. Try again.';
  if (s.contains('network') || s.contains('unavailable'))
    return 'No connection. Check your internet.';
  return 'Something went wrong: $s';
}
