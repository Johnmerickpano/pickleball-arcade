import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pickleball_arcade/game/match_config.dart';
import 'package:pickleball_arcade/game/match_snapshot.dart';
import 'package:pickleball_arcade/network/lan/lan_client.dart';
import 'package:pickleball_arcade/network/lan/lan_host.dart';

/// Real sockets on loopback: host + clients, no beacon.
void main() {
  final local = InternetAddress.loopbackIPv4;

  Future<LanHost> host(MatchMode mode) async {
    final h = LanHost(mode: mode, hostName: 'Hosty', port: 0, beacon: false);
    await h.start();
    return h;
  }

  Future<void> until(bool Function() cond) async {
    for (var i = 0; i < 100 && !cond(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(cond(), isTrue);
  }

  test('a guest joins, gets seat b0 and sees the lobby', () async {
    final h = await host(MatchMode.singles);
    final c = await LanClient.connect(local, h.boundPort, name: 'Guesty');
    expect(c.seat, 'b0');
    await until(() => c.seatNames.length == 2);
    expect(c.seatNames, {'a0': 'Hosty', 'b0': 'Guesty'});
    expect(c.mode, MatchMode.singles);
    expect(h.seatNames, {'a0': 'Hosty', 'b0': 'Guesty'});
    expect(h.openSeats, 0);
    await c.close();
    await h.close();
  });

  test('a full game refuses another player', () async {
    final h = await host(MatchMode.singles);
    final c = await LanClient.connect(local, h.boundPort, name: 'One');
    await expectLater(
      LanClient.connect(local, h.boundPort, name: 'Two'),
      throwsA(isA<LanJoinException>()
          .having((e) => e.message, 'message', contains('full'))),
    );
    await c.close();
    await h.close();
  });

  test('doubles hands out seats in order and starts everyone', () async {
    final h = await host(MatchMode.doubles);
    final c1 = await LanClient.connect(local, h.boundPort, name: 'P2');
    final c2 = await LanClient.connect(local, h.boundPort, name: 'P3');
    expect([c1.seat, c2.seat], ['b0', 'a1']);
    h.startMatch();
    await until(() => c1.started && c2.started);
    await expectLater(
      LanClient.connect(local, h.boundPort, name: 'Late'),
      throwsA(isA<LanJoinException>()
          .having((e) => e.message, 'message', contains('started'))),
    );
    await c1.close();
    await c2.close();
    await h.close();
  });

  test('snapshots reach guests and inputs reach the host', () async {
    final h = await host(MatchMode.singles);
    final c = await LanClient.connect(local, h.boundPort, name: 'G');
    h.startMatch();
    await until(() => c.started);

    final gotState = c.states.first;
    h.pushState(const MatchSnapshot(
      ball: [1, 2, 3, 0, 0, 0],
      ballLive: true,
      players: {
        'a0': [5, 6, 0],
        'b0': [40, 10, 0]
      },
      referee: {
        's': [3, 1]
      },
      callout: 'hi',
    ));
    final s = await gotState.timeout(const Duration(seconds: 2));
    expect(s.ball.take(3), [1, 2, 3]);
    expect(s.players['b0'], [40, 10, 0]);
    expect(s.callout, 'hi');

    final gotInput = h.inputs.first;
    c.sendInput(const PlayerInput(mx: 0.5, swingSeq: 3));
    final (seat, input) = await gotInput.timeout(const Duration(seconds: 2));
    expect(seat, 'b0');
    expect(input.mx, 0.5);
    expect(input.swingSeq, 3);

    await c.close();
    await h.close();
  });

  test('a guest dropping mid-match is reported, and the host closing is too',
      () async {
    final h = await host(MatchMode.doubles);
    final c1 = await LanClient.connect(local, h.boundPort, name: 'A');
    final c2 = await LanClient.connect(local, h.boundPort, name: 'B');
    h.startMatch();
    await until(() => c1.started && c2.started);

    final left = h.seatLeft.first;
    await c1.close();
    expect(await left.timeout(const Duration(seconds: 2)), 'b0');

    await h.close();
    await c2.hostLost.timeout(const Duration(seconds: 2));
    expect(c2.hostIsGone, isTrue);
    await c2.close();
  });

  test('a guest leaving the lobby frees the seat', () async {
    final h = await host(MatchMode.singles);
    final c = await LanClient.connect(local, h.boundPort, name: 'Bye');
    await until(() => h.openSeats == 0);
    await c.close();
    await until(() => h.openSeats == 1);
    final again = await LanClient.connect(local, h.boundPort, name: 'Hi');
    expect(again.seat, 'b0');
    await again.close();
    await h.close();
  });
}
