import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../game/match_config.dart';
import '../network/app_services.dart';
import '../network/lan/lan_client.dart';
import '../network/lan/lan_discovery.dart';
import '../network/lan/lan_host.dart';
import '../network/lan/lan_protocol.dart';
import '../network/match_link.dart';
import 'arcade_theme.dart';
import 'game_screen.dart';
import 'multiplayer_widgets.dart';

/// Play with friends on the same Wi-Fi or phone hotspot, no internet needed.
/// One phone hosts; the others find it in the list (or type its address).
/// These matches never count for the leaderboard.
class LanLobbyScreen extends StatefulWidget {
  const LanLobbyScreen({super.key, this.mode = MatchMode.singles});
  final MatchMode mode;

  @override
  State<LanLobbyScreen> createState() => _LanLobbyScreenState();
}

class _LanLobbyScreenState extends State<LanLobbyScreen> {
  final _services = AppServices.instance;
  final _addressField = TextEditingController();

  late MatchMode _mode = widget.mode;
  LanDiscovery? _discovery;
  LanHost? _host;
  LanClient? _client;
  List<String> _myIps = const [];
  bool _busy = false, _launched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startDiscovery();
  }

  void _startDiscovery() {
    _discovery = LanDiscovery()
      ..addListener(_refresh)
      ..start();
  }

  void _stopDiscovery() {
    _discovery?.removeListener(_refresh);
    _discovery?.dispose();
    _discovery = null;
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _hostGame() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _stopDiscovery();
      final host = LanHost(
          mode: _mode,
          hostName: _services.playerName,
          hostKit: _services.playerKit);
      await host.start();
      _myIps = await localIpv4Addresses();
      host.addListener(_refresh);
      setState(() => _host = host);
    } catch (e) {
      setState(() => _error = 'Could not host: $e');
      _startDiscovery();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(InternetAddress address, int port) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final client = await LanClient.connect(address, port,
          name: _services.playerName, kit: _services.playerKit);
      if (!mounted) {
        await client.close();
        return;
      }
      _stopDiscovery();
      client.addListener(_onClientChange);
      setState(() => _client = client);
      _onClientChange();
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _joinByAddress() {
    final text = _addressField.text.trim();
    final parts = text.split(':');
    final ip = InternetAddress.tryParse(parts.first);
    if (ip == null) {
      setState(() => _error = 'Enter the host\'s address, like 192.168.43.1');
      return;
    }
    _join(
        ip,
        parts.length > 1
            ? int.tryParse(parts[1]) ?? Lan.gamePort
            : Lan.gamePort);
  }

  void _onClientChange() {
    final c = _client;
    if (c == null || !mounted) return;
    if (c.hostIsGone && !_launched) {
      c.removeListener(_onClientChange);
      c.close();
      setState(() {
        _client = null;
        _error = 'The host closed the game.';
      });
      _startDiscovery();
      return;
    }
    if (c.started) {
      _launchGuest(c);
      return;
    }
    setState(() {});
  }

  void _startMatch() {
    final host = _host;
    if (host == null || _launched) return;
    _launched = true;
    host.removeListener(_refresh);
    host.startMatch();
    final config = MatchConfig(
      mode: host.mode,
      role: NetRole.host,
      localSeat: 'a0',
      remoteSeats: host.guestSeats,
      seatNames: host.seatNames,
      seatKits: host.seatKits,
    );
    _open(config, MatchSession(host: host, ranked: false, leave: host.close));
  }

  void _launchGuest(LanClient c) {
    if (_launched) return;
    _launched = true;
    c.removeListener(_onClientChange);
    final config = MatchConfig(
      mode: c.mode,
      role: NetRole.guest,
      localSeat: c.seat,
      seatNames: c.seatNames,
      seatKits: c.seatKits,
    );
    _open(config, MatchSession(guest: c, ranked: false, leave: c.close));
  }

  void _open(MatchConfig config, MatchSession session) {
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => GameScreen(config: config, session: session),
    ));
  }

  @override
  void dispose() {
    _stopDiscovery();
    _addressField.dispose();
    if (!_launched) {
      _host?.removeListener(_refresh);
      _host?.close();
      _client?.removeListener(_onClientChange);
      _client?.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = _host?.mode ?? _client?.mode ?? _mode;
    final title = 'HOTSPOT · ${mode == MatchMode.doubles ? '2 V 2' : '1 V 1'}';
    return Scaffold(
      body: ArcadeBackground(
        child: SafeArea(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArcadeTopBar(
              title: title,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wifi_tethering_rounded,
                    color: Arcade.lime, size: 20),
                const SizedBox(width: 6),
                Text('NO INTERNET NEEDED',
                    style: Arcade.label(11, color: Arcade.muted)),
              ]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: _host != null
                    ? _hostView(_host!)
                    : _client != null
                        ? _guestView(_client!)
                        : _entry(),
              ),
            ),
            if (_error != null) ErrorBanner(_error!),
          ]),
        ),
      ),
    );
  }

  Widget _entry() {
    final games = _discovery?.games ?? const <LanGame>[];
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: SingleChildScrollView(
          child: ArcadePanel(
            title: 'HOST',
            accent: Arcade.lime,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ModePicker(
                      value: _mode,
                      onChanged:
                          _busy ? null : (m) => setState(() => _mode = m)),
                  const SizedBox(height: 8),
                  const Text(
                      '1. Turn on your phone\'s hotspot.\n2. Friends connect to it.\n3. Tap HOST GAME. Empty seats are played by the CPU.',
                      style: TextStyle(
                          color: Arcade.muted, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 10),
                  ArcadeButton(
                    label: 'HOST GAME',
                    icon: Icons.wifi_tethering_rounded,
                    onPressed: _busy ? null : _hostGame,
                  ),
                ]),
          ),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: ArcadePanel(
          title: 'JOIN A GAME NEARBY',
          accent: Arcade.teal,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (games.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: WaitingLabel('LOOKING FOR GAMES ON THIS WI-FI…'),
              )
            else
              for (final g in games.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ArcadeButton(
                    label: g.hostName,
                    subtitle:
                        '${g.mode == 'doubles' ? '2 V 2' : '1 V 1'}  •  ${g.open > 0 ? '${g.open} open' : 'full'}  •  ${g.address.address}',
                    icon: Icons.sports_tennis_rounded,
                    color: Arcade.teal,
                    height: 48,
                    onPressed: _busy || g.open <= 0
                        ? null
                        : () => _join(g.address, g.port),
                  ),
                ),
            if (_discovery?.error != null)
              Text(_discovery!.error!,
                  style: const TextStyle(color: Arcade.coral, fontSize: 11)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _addressField,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: Arcade.label(14, spacing: 1),
                  decoration: const InputDecoration(
                      labelText: 'OR HOST ADDRESS', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 90,
                child: ArcadeButton(
                  label: 'JOIN',
                  color: Arcade.teal,
                  compact: true,
                  height: 42,
                  onPressed: _busy ? null : _joinByAddress,
                ),
              ),
            ]),
          ]),
        ),
      ),
    ]);
  }

  Widget _hostView(LanHost host) {
    final full = host.openSeats <= 0;
    return Row(children: [
      SizedBox(
        width: 240,
        child: ArcadePanel(
          title: 'YOU ARE HOSTING',
          accent: Arcade.lime,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            WaitingLabel(full ? 'EVERYONE IS IN' : 'WAITING FOR FRIENDS'),
            const SizedBox(height: 8),
            Text(
              _myIps.isEmpty
                  ? 'Friends will see your game in their list.'
                  : 'Friends see your game in their list, or can type:\n${_myIps.join('  /  ')}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Arcade.muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            ArcadeButton(
              label: 'START MATCH',
              subtitle: full ? 'All seats filled' : 'CPU fills empty seats',
              icon: Icons.play_arrow_rounded,
              onPressed: _startMatch,
            ),
          ]),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: SeatLineup(
            mode: host.mode,
            names: host.seatNames,
            kits: host.seatKits,
            localSeat: 'a0',
            emptyLabel: 'CPU'),
      ),
    ]);
  }

  Widget _guestView(LanClient c) {
    return Row(children: [
      SizedBox(
        width: 240,
        child: ArcadePanel(
          title: 'JOINED',
          accent: Arcade.teal,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const WaitingLabel('WAITING FOR HOST TO START'),
            const SizedBox(height: 8),
            Text('Host: ${c.seatNames['a0'] ?? '…'}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Arcade.muted, fontSize: 12)),
          ]),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: SeatLineup(
            mode: c.mode,
            names: c.seatNames,
            kits: c.seatKits,
            localSeat: c.seat,
            emptyLabel: 'OPEN'),
      ),
    ]);
  }
}
