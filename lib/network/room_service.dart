import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';

import '../game/match_config.dart';
import '../game/match_snapshot.dart';

class SeatInfo {
  const SeatInfo(this.uid, this.name, [this.kit]);
  final String uid, name;

  /// Character + paddle code, or null for players on older versions.
  final String? kit;
}

class RoomInfo {
  const RoomInfo({
    required this.code,
    required this.hostUid,
    required this.mode,
    required this.status,
    required this.seats,
  });

  final String code, hostUid, status;
  final MatchMode mode;
  final Map<String, SeatInfo> seats;

  bool get playing => status == 'playing';

  factory RoomInfo.fromSnapshot(String code, Object? raw) {
    final j = (raw as Map?) ?? const {};
    final seats = <String, SeatInfo>{};
    ((j['seats'] as Map?) ?? const {}).forEach((k, v) {
      final m = v as Map;
      seats[k as String] = SeatInfo(m['uid'] as String,
          m['name'] as String? ?? 'Player', m['kit'] as String?);
    });
    return RoomInfo(
      code: code,
      hostUid: j['host'] as String? ?? '',
      mode: j['mode'] == 'doubles' ? MatchMode.doubles : MatchMode.singles,
      status: j['status'] as String? ?? 'closed',
      seats: seats,
    );
  }
}

/// Realtime Database layout (host-authoritative):
///
/// rooms/{code}
///   host, mode, status ('lobby' | 'playing' | 'closed'), createdAt
///   seats/{a0|b0|a1|b1} = {uid, name, kit}
///   state               = MatchSnapshot JSON   (host writes ~15 Hz)
///   inputs/{seat}       = PlayerInput JSON     (each guest writes its own)
class RoomService {
  RoomService({FirebaseDatabase? db}) : _db = db ?? FirebaseDatabase.instance;
  final FirebaseDatabase _db;

  DatabaseReference _room(String code) => _db.ref('rooms/$code');

  static List<String> seatOrder(MatchMode m) => seatOrderFor(m);

  Future<String> createRoom({
    required String uid,
    required String name,
    required MatchMode mode,
    String? kit,
  }) async {
    final rng = math.Random.secure();
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    for (var attempt = 0; attempt < 5; attempt++) {
      final code =
          List.generate(5, (_) => alphabet[rng.nextInt(alphabet.length)])
              .join();
      final ref = _room(code);
      final existing = await ref.child('host').get();
      if (existing.exists) continue;
      await ref.set({
        'host': uid,
        'mode': mode.name,
        'status': 'lobby',
        'createdAt': ServerValue.timestamp,
        'seats': {
          'a0': {'uid': uid, 'name': name, if (kit != null) 'kit': kit},
        },
      });
      // If the host drops, the room disappears with it.
      await ref.onDisconnect().remove();
      return code;
    }
    throw StateError('Could not allocate a room code');
  }

  /// Claims the first free seat atomically. Returns the seat key.
  Future<String> joinRoom({
    required String code,
    required String uid,
    required String name,
    String? kit,
  }) async {
    final info = RoomInfo.fromSnapshot(code, (await _room(code).get()).value);
    if (info.hostUid.isEmpty) throw StateError('Room $code not found');
    if (info.status != 'lobby') throw StateError('Match already started');

    for (final entry in info.seats.entries) {
      if (entry.value.uid == uid) return entry.key; // rejoin
    }
    // One transaction per seat (security rules only allow writing a single
    // seat), so two players racing for the same seat can't both win it.
    for (final seat in seatOrder(info.mode)) {
      if (info.seats.containsKey(seat)) continue;
      final ref = _room(code).child('seats/$seat');
      final result = await ref.runTransaction((current) {
        if (current != null) return Transaction.abort();
        return Transaction.success(
            {'uid': uid, 'name': name, if (kit != null) 'kit': kit});
      });
      if (result.committed) {
        await ref.onDisconnect().remove();
        return seat;
      }
    }
    throw StateError('Room is full');
  }

  Stream<RoomInfo> watchRoom(String code) => _room(code)
      .onValue
      .map((e) => RoomInfo.fromSnapshot(code, e.snapshot.value));

  Future<void> startMatch(String code) =>
      _room(code).child('status').set('playing');

  Future<void> leave(String code, {String? seat, bool isHost = false}) async {
    if (isHost) {
      await _room(code).remove();
    } else if (seat != null) {
      // Inputs first: the rules check seat ownership to allow the delete.
      await _room(code).child('inputs/$seat').remove();
      await _room(code).child('seats/$seat').remove();
    }
  }

  // ----- in-match sync

  Future<void> pushState(String code, MatchSnapshot s) =>
      _room(code).child('state').set(s.toJson());

  Stream<MatchSnapshot> watchState(String code) => _room(code)
      .child('state')
      .onValue
      .where((e) => e.snapshot.value != null)
      .map((e) => MatchSnapshot.fromJson(e.snapshot.value as Map));

  Future<void> sendInput(String code, String seat, PlayerInput i) =>
      _room(code).child('inputs/$seat').set(i.toJson());

  /// Emits (seat, input) for every guest input change.
  Stream<(String, PlayerInput)> watchInputs(String code) {
    final ref = _room(code).child('inputs');
    final controller = StreamController<(String, PlayerInput)>();
    void emit(DatabaseEvent e) {
      final key = e.snapshot.key;
      final v = e.snapshot.value;
      if (key != null && v is Map)
        controller.add((key, PlayerInput.fromJson(v)));
    }

    final subs = [
      ref.onChildAdded.listen(emit),
      ref.onChildChanged.listen(emit)
    ];
    controller.onCancel = () async {
      for (final s in subs) {
        await s.cancel();
      }
    };
    return controller.stream;
  }
}
