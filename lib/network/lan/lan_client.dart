import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../game/match_config.dart';
import '../../game/match_snapshot.dart';
import '../match_link.dart';
import 'lan_protocol.dart';

/// A guest's connection to a [LanHost]: lobby updates first, then the match.
class LanClient extends ChangeNotifier implements GuestLink {
  LanClient._(this._socket, this.seat);

  final Socket _socket;

  /// The seat the host gave this player.
  final String seat;

  MatchMode mode = MatchMode.singles;
  Map<String, String> seatNames = const {};
  Map<String, String> seatKits = const {};
  bool started = false;

  final _states = StreamController<MatchSnapshot>.broadcast();
  final _lost = Completer<void>();
  bool _closed = false;

  /// Connects and joins. Throws a [LanJoinException] with a message a player
  /// can act on if the host refuses or cannot be reached.
  static Future<LanClient> connect(
    InternetAddress address,
    int port, {
    required String name,
    String? kit,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final Socket socket;
    try {
      socket = await Socket.connect(address, port, timeout: timeout);
    } catch (_) {
      throw const LanJoinException(
          'Could not reach that game. Are you on the same Wi-Fi or hotspot?');
    }
    socket.setOption(SocketOption.tcpNoDelay, true);
    sendLine(socket, {
      't': LanMsg.hello,
      'name': name,
      if (kit != null) 'kit': kit,
      'v': Lan.protocolVersion,
    });

    final first = Completer<String>();
    LanClient? client;
    final early = <Map<String, Object?>>[];
    readLines(socket).listen(
      (m) {
        final c = client;
        if (c != null) {
          c._onMessage(m);
          return;
        }
        if (first.isCompleted) {
          early.add(m); // lobby can arrive before the client object exists
          return;
        }
        switch (m['t']) {
          case LanMsg.welcome:
            first.complete(m['seat'] as String);
          case LanMsg.reject:
            first.completeError(LanJoinException(
                m['reason'] as String? ?? 'The host refused.'));
        }
      },
      onDone: () {
        if (!first.isCompleted)
          first.completeError(
              const LanJoinException('The host closed the connection.'));
        client?._hostGone();
      },
      onError: (_) {
        if (!first.isCompleted)
          first.completeError(const LanJoinException('Connection lost.'));
        client?._hostGone();
      },
      cancelOnError: true,
    );

    try {
      final seat = await first.future.timeout(timeout);
      client = LanClient._(socket, seat);
      for (final m in early) {
        client._onMessage(m);
      }
      return client;
    } on TimeoutException {
      socket.destroy();
      throw const LanJoinException('The host did not answer.');
    } catch (_) {
      socket.destroy();
      rethrow;
    }
  }

  void _onMessage(Map<String, Object?> m) {
    switch (m['t']) {
      case LanMsg.lobby:
        mode = m['mode'] == 'doubles' ? MatchMode.doubles : MatchMode.singles;
        seatNames = ((m['seats'] as Map?) ?? const {})
            .map((k, v) => MapEntry('$k', '$v'));
        seatKits = ((m['kits'] as Map?) ?? const {})
            .map((k, v) => MapEntry('$k', '$v'));
        notifyListeners();
      case LanMsg.start:
        started = true;
        notifyListeners();
      case LanMsg.state:
        final s = m['s'];
        if (s is Map && !_states.isClosed)
          _states.add(MatchSnapshot.fromJson(s));
      case LanMsg.closed:
        _hostGone();
    }
  }

  void _hostGone() {
    if (!_lost.isCompleted) _lost.complete();
    notifyListeners();
  }

  bool get hostIsGone => _lost.isCompleted;

  // ------------------------------------------------------------- GuestLink

  @override
  Duration get tick => Lan.tick;

  @override
  Stream<MatchSnapshot> get states => _states.stream;

  @override
  void sendInput(PlayerInput input) {
    if (_closed) return;
    sendLine(_socket, {'t': LanMsg.input, 'i': input.toJson()});
  }

  @override
  Future<void> get hostLost => _lost.future;

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _socket.destroy();
    await _states.close();
  }
}

class LanJoinException implements Exception {
  const LanJoinException(this.message);
  final String message;
  @override
  String toString() => message;
}
