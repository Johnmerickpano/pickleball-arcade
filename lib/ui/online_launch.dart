import 'package:flutter/material.dart';

import '../game/match_config.dart';
import '../network/app_services.dart';
import '../network/match_link.dart';
import '../network/room_service.dart';
import 'game_screen.dart';

/// Starts an online (Firebase) match from a room, replacing the lobby or
/// matchmaking screen. Online matches count for the leaderboard.
void launchOnlineMatch(
  BuildContext context, {
  required RoomInfo room,
  required String seat,
  required bool isHost,
}) {
  final rooms = AppServices.instance.rooms;
  final remote =
      isHost ? room.seats.keys.where((s) => s != seat).toSet() : <String>{};
  final config = MatchConfig(
    mode: room.mode,
    role: isHost ? NetRole.host : NetRole.guest,
    localSeat: seat,
    remoteSeats: remote,
    seatNames: room.seats.map((k, v) => MapEntry(k, v.name)),
    seatKits: {
      for (final e in room.seats.entries)
        if (e.value.kit != null) e.key: e.value.kit!,
    },
  );
  final hostLink =
      isHost ? FirebaseHostLink(rooms, room.code, remoteSeats: remote) : null;
  final guestLink = isHost ? null : FirebaseGuestLink(rooms, room.code, seat);
  final session = MatchSession(
    host: hostLink,
    guest: guestLink,
    ranked: true,
    leave: () async {
      await hostLink?.close();
      await guestLink?.close();
      await rooms.leave(room.code, seat: seat, isHost: isHost);
    },
  );
  Navigator.of(context).pushReplacement(MaterialPageRoute(
    builder: (_) => GameScreen(config: config, session: session),
  ));
}
