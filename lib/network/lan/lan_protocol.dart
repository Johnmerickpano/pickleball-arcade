import 'dart:convert';
import 'dart:io';

/// Local multiplayer over Wi-Fi or a phone hotspot, no internet needed.
///
/// * Discovery: the host broadcasts a small UDP beacon every second on
///   [beaconPort]; joiners listen and list the games they hear.
/// * Match: guests open a TCP connection to the host on [gamePort] and both
///   sides exchange newline-delimited JSON messages ([LanMsg]).
///
/// The host runs the only simulation (same model as online play).
abstract final class Lan {
  static const app = 'pickleball_arcade';
  static const protocolVersion = 1;
  static const gamePort = 47800;
  static const beaconPort = 47801;
  static const beaconEvery = Duration(seconds: 1);

  /// LAN can afford a faster snapshot rate than the internet path.
  static const tick = Duration(milliseconds: 33);
}

/// Message types.
abstract final class LanMsg {
  // guest -> host
  static const hello = 'hello'; // {name, v}
  static const input = 'input'; // {i: PlayerInput}
  // host -> guest
  static const welcome = 'welcome'; // {seat}
  static const reject = 'reject'; // {reason}
  static const lobby = 'lobby'; // {mode, seats: {seat: name}}
  static const start = 'start';
  static const state = 'state'; // {s: MatchSnapshot}
  static const closed = 'closed';
}

/// Writes one JSON message per line.
void sendLine(Socket socket, Map<String, Object?> msg) {
  try {
    socket.write('${jsonEncode(msg)}\n');
  } catch (_) {
    // Socket already closed; the reader side handles the disconnect.
  }
}

/// Splits a socket's bytes into decoded JSON messages, skipping bad lines.
Stream<Map<String, Object?>> readLines(Socket socket) => utf8.decoder
    .bind(socket)
    .transform(const LineSplitter())
    .map((line) {
      try {
        final v = jsonDecode(line);
        return v is Map<String, Object?> ? v : null;
      } catch (_) {
        return null;
      }
    })
    .where((m) => m != null)
    .cast<Map<String, Object?>>();

/// A game a joiner heard about on the local network.
class LanGame {
  const LanGame(
      {required this.address,
      required this.port,
      required this.hostName,
      required this.mode,
      required this.open});

  final InternetAddress address;
  final int port;
  final String hostName, mode;
  final int open;

  String get key => '${address.address}:$port';

  static LanGame? fromBeacon(Datagram d) {
    try {
      final j = jsonDecode(utf8.decode(d.data));
      if (j is! Map || j['app'] != Lan.app || j['v'] != Lan.protocolVersion)
        return null;
      return LanGame(
        address: d.address,
        port: (j['port'] as num).toInt(),
        hostName: j['name'] as String? ?? 'Host',
        mode: j['mode'] as String? ?? 'singles',
        open: (j['open'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}

/// This device's IPv4 addresses on local networks (what friends type in to
/// join by address). Hotspot interfaces are usually 192.168.x.1.
Future<List<String>> localIpv4Addresses() async {
  try {
    final ifaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4, includeLoopback: false);
    final out = <String>[];
    for (final i in ifaces) {
      for (final a in i.addresses) {
        final ip = a.address;
        if (ip.startsWith('192.168.') ||
            ip.startsWith('10.') ||
            _is172Private(ip)) out.add(ip);
      }
    }
    return out;
  } catch (_) {
    return const [];
  }
}

bool _is172Private(String ip) {
  if (!ip.startsWith('172.')) return false;
  final second = int.tryParse(ip.split('.')[1]) ?? 0;
  return second >= 16 && second <= 31;
}

/// Broadcast targets: the limited broadcast plus each local /24's broadcast.
/// A phone hosting a hotspot often only reaches its guests through the
/// latter, because 255.255.255.255 leaves through mobile data instead.
Future<List<InternetAddress>> broadcastTargets() async {
  final out = <InternetAddress>[InternetAddress('255.255.255.255')];
  for (final ip in await localIpv4Addresses()) {
    final parts = ip.split('.');
    out.add(InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'));
  }
  return out;
}
