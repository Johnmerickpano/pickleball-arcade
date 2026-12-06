import 'package:firebase_database/firebase_database.dart';

import '../game/match_config.dart';
import 'room_service.dart';

/// Quick match: public rooms listed in a queue per mode.
///
/// Realtime Database layout:
///   queue/{singles|doubles}/{code} = {host, createdAt}
///
/// A player first tries to join the oldest open room in the queue (seats are
/// claimed by transaction in [RoomService.joinRoom], so two joiners can't take
/// the same seat). If none has room, they open their own and wait. The entry
/// is removed when the match starts, and automatically if the host drops.
class MatchmakingService {
  MatchmakingService({required this.rooms, FirebaseDatabase? db})
      : _db = db ?? FirebaseDatabase.instance;

  final RoomService rooms;
  final FirebaseDatabase _db;

  DatabaseReference _queue(MatchMode m) => _db.ref('queue/${m.name}');

  /// Joins the oldest open public room, or returns null if there is none.
  /// With [olderThan] (server ms), only rooms created before it count; a host
  /// still waiting uses this to fold into an earlier room instead of two
  /// players each waiting in their own.
  Future<(String code, String seat)?> tryJoin({
    required MatchMode mode,
    required String uid,
    required String name,
    String? kit,
    int? olderThan,
  }) async {
    final snap =
        await _queue(mode).orderByChild('createdAt').limitToFirst(15).get();
    for (final entry in snap.children) {
      final code = entry.key;
      if (code == null) continue;
      final host = entry.child('host').value;
      final created = (entry.child('createdAt').value as num?)?.toInt() ?? 0;
      if (host == uid) continue;
      if (olderThan != null && created >= olderThan) continue;
      try {
        final seat =
            await rooms.joinRoom(code: code, uid: uid, name: name, kit: kit);
        return (code, seat);
      } catch (_) {
        // Full, started, or gone. Clear the entry if its room no longer exists
        // (the rules allow anyone to remove such a stale entry).
        try {
          final exists = (await _db.ref('rooms/$code/host').get()).exists;
          if (!exists) await entry.ref.remove();
        } catch (_) {}
      }
    }
    return null;
  }

  /// Opens a public room and lists it. Returns (code, createdAt).
  Future<(String, int)> openRoom(
      {required MatchMode mode,
      required String uid,
      required String name,
      String? kit}) async {
    final code =
        await rooms.createRoom(uid: uid, name: name, mode: mode, kit: kit);
    final ref = _queue(mode).child(code);
    await ref.set({'host': uid, 'createdAt': ServerValue.timestamp});
    await ref.onDisconnect().remove();
    final created =
        ((await ref.child('createdAt').get()).value as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch;
    return (code, created);
  }

  /// Takes a room off the queue (match started, or the host gave up).
  Future<void> unlist(MatchMode mode, String code) async {
    try {
      await _queue(mode).child(code).remove();
    } catch (_) {}
  }
}
