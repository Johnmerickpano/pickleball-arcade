import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'lan_protocol.dart';

/// Listens for host beacons and keeps a list of games heard recently.
class LanDiscovery extends ChangeNotifier {
  LanDiscovery({this.port = Lan.beaconPort});

  final int port;
  RawDatagramSocket? _socket;
  Timer? _prune;
  final Map<String, (LanGame, DateTime)> _games = {};
  String? error;

  static const _wifi = MethodChannel('pickleball/wifi');

  List<LanGame> get games => _games.values.map((e) => e.$1).toList()
    ..sort((a, b) => a.hostName.compareTo(b.hostName));

  Future<void> start() async {
    // Many Android phones drop broadcast packets unless an app holds a
    // multicast lock (see MainActivity.kt).
    try {
      await _wifi.invokeMethod('acquireMulticastLock');
    } catch (_) {
      // Not on Android, or in tests.
    }
    try {
      _socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port,
          reuseAddress: true);
      _socket!.broadcastEnabled = true;
      _socket!.listen((event) {
        if (event != RawSocketEvent.read) return;
        final d = _socket?.receive();
        if (d == null) return;
        final g = LanGame.fromBeacon(d);
        if (g == null) return;
        final prev = _games[g.key]?.$1;
        _games[g.key] = (g, DateTime.now());
        if (prev == null || prev.open != g.open || prev.hostName != g.hostName)
          notifyListeners();
      });
    } catch (e) {
      error =
          'Could not listen for local games ($e). You can still join by address.';
      notifyListeners();
    }
    _prune = Timer.periodic(const Duration(seconds: 1), (_) {
      final cutoff =
          DateTime.now().subtract(const Duration(milliseconds: 3500));
      final before = _games.length;
      _games.removeWhere((_, v) => v.$2.isBefore(cutoff));
      if (_games.length != before) notifyListeners();
    });
  }

  @override
  void dispose() {
    _prune?.cancel();
    _socket?.close();
    _wifi.invokeMethod('releaseMulticastLock').catchError((_) => null);
    super.dispose();
  }
}
