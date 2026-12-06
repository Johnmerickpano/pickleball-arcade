import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../game/match_config.dart';
import '../../game/match_snapshot.dart';
import '../match_link.dart';
import 'lan_protocol.dart';

class _Guest {
  _Guest(this.socket, this.name, this.kit);
  final Socket socket;
  final String name;
  final String? kit;
}

/// Hosts a local match: a TCP server guests connect to, plus a UDP beacon so
/// they can find it. The host always sits in seat a0.
class LanHost extends ChangeNotifier implements HostLink {
  LanHost(
      {required this.mode,
      required this.hostName,
      this.hostKit,
      this.port = Lan.gamePort,
      this.beacon = true});

  final MatchMode mode;
  final String hostName;

  /// The host's character + paddle code.
  final String? hostKit;
  final int port;
  final bool beacon;

  ServerSocket? _server;
  RawDatagramSocket? _udp;
  Timer? _beaconTimer;
  final Map<String, _Guest> _guests = {};
  final _inputCtl = StreamController<(String, PlayerInput)>.broadcast();
  final _leftCtl = StreamController<String>.broadcast();
  bool _started = false, _closed = false;

  bool get started => _started;

  /// The port actually listened on (falls back to any free port).
  int get boundPort => _server?.port ?? port;

  List<String> get seatOrder => seatOrderFor(mode);

  /// seat -> player name, host included.
  Map<String, String> get seatNames => {
        'a0': hostName,
        for (final e in _guests.entries) e.key: e.value.name,
      };

  /// seat -> kit code for everyone who sent one.
  Map<String, String> get seatKits => {
        if (hostKit != null) 'a0': hostKit!,
        for (final e in _guests.entries)
          if (e.value.kit != null) e.key: e.value.kit!,
      };

  Set<String> get guestSeats => _guests.keys.toSet();

  int get openSeats => seatOrder.length - 1 - _guests.length;

  Future<void> start() async {
    try {
      _server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    } on SocketException {
      _server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    }
    _server!.listen(_onClient, onError: (_) {});
    if (beacon) {
      _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _udp!.broadcastEnabled = true;
      final targets = await broadcastTargets();
      void send() {
        if (_started || _closed) return;
        final data = utf8.encode(jsonEncode({
          'app': Lan.app,
          'v': Lan.protocolVersion,
          'name': hostName,
          'mode': mode.name,
          'port': boundPort,
          'open': openSeats,
        }));
        for (final t in targets) {
          try {
            _udp?.send(data, t, Lan.beaconPort);
          } catch (_) {
            // A target can be unreachable (e.g. no Wi-Fi); the others still go.
          }
        }
      }

      send();
      _beaconTimer = Timer.periodic(Lan.beaconEvery, (_) => send());
    }
  }

  void _onClient(Socket socket) {
    socket.setOption(SocketOption.tcpNoDelay, true);
    String? seat;
    readLines(socket).listen(
      (m) {
        switch (m['t']) {
          case LanMsg.hello:
            if (seat != null) return;
            final reason = _started
                ? 'The match has already started.'
                : m['v'] != Lan.protocolVersion
                    ? 'Different game version. Update the app on both phones.'
                    : openSeats <= 0
                        ? 'The game is full.'
                        : null;
            if (reason != null) {
              sendLine(socket, {'t': LanMsg.reject, 'reason': reason});
              socket.destroy();
              return;
            }
            seat = seatOrder
                .firstWhere((s) => s != 'a0' && !_guests.containsKey(s));
            final name = (m['name'] as String?)?.trim();
            _guests[seat!] = _Guest(
                socket,
                name == null || name.isEmpty ? 'Player' : name,
                m['kit'] as String?);
            sendLine(socket, {'t': LanMsg.welcome, 'seat': seat});
            _broadcastLobby();
          case LanMsg.input:
            final i = m['i'];
            if (seat != null && _started && i is Map)
              _inputCtl.add((seat!, PlayerInput.fromJson(i)));
        }
      },
      onDone: () => _drop(seat, socket),
      onError: (_) => _drop(seat, socket),
      cancelOnError: true,
    );
  }

  void _drop(String? seat, Socket socket) {
    socket.destroy();
    if (_closed || seat == null || _guests[seat]?.socket != socket) return;
    _guests.remove(seat);
    if (_started) {
      if (!_leftCtl.isClosed) _leftCtl.add(seat);
    } else {
      _broadcastLobby();
    }
  }

  void _broadcastLobby() {
    final msg = {
      't': LanMsg.lobby,
      'mode': mode.name,
      'seats': seatNames,
      'kits': seatKits,
    };
    for (final g in _guests.values) {
      sendLine(g.socket, msg);
    }
    notifyListeners();
  }

  /// Locks the seats and tells every guest to start; the CPU plays the rest.
  void startMatch() {
    if (_started) return;
    _started = true;
    _beaconTimer?.cancel();
    for (final g in _guests.values) {
      sendLine(g.socket, {'t': LanMsg.start});
    }
    notifyListeners();
  }

  // ------------------------------------------------------------- HostLink

  @override
  Duration get tick => Lan.tick;

  @override
  void pushState(MatchSnapshot s) {
    final line = '${jsonEncode({'t': LanMsg.state, 's': s.toJson()})}\n';
    for (final g in _guests.values) {
      try {
        g.socket.write(line);
      } catch (_) {}
    }
  }

  @override
  Stream<(String, PlayerInput)> get inputs => _inputCtl.stream;

  @override
  Stream<String> get seatLeft => _leftCtl.stream;

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _beaconTimer?.cancel();
    final guests = _guests.values.toList();
    _guests.clear();
    for (final g in guests) {
      sendLine(g.socket, {'t': LanMsg.closed});
      await g.socket.flush().catchError((_) {});
      g.socket.destroy();
    }
    _guests.clear();
    await _server?.close();
    _udp?.close();
    await _inputCtl.close();
    await _leftCtl.close();
  }
}
