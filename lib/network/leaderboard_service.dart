import 'package:cloud_firestore/cloud_firestore.dart';

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.uid,
    required this.name,
    required this.wins,
    required this.losses,
  });

  final String uid, name;
  final int wins, losses;

  double get winRate => wins + losses == 0 ? 0 : wins / (wins + losses);

  factory LeaderboardEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? const {};
    return LeaderboardEntry(
      uid: d.id,
      name: j['name'] as String? ?? 'Player',
      wins: (j['wins'] as num? ?? 0).toInt(),
      losses: (j['losses'] as num? ?? 0).toInt(),
    );
  }
}

/// Firestore: leaderboard/{uid} = {name, wins, losses, updatedAt}.
/// One write per finished match keeps this well inside the free tier.
class LeaderboardService {
  LeaderboardService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('leaderboard');

  Future<void> recordResult({
    required String uid,
    required String name,
    required bool won,
  }) {
    return _col.doc(uid).set({
      'name': name,
      'wins': FieldValue.increment(won ? 1 : 0),
      'losses': FieldValue.increment(won ? 0 : 1),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<List<LeaderboardEntry>> top({int limit = 25}) => _col
      .orderBy('wins', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map(LeaderboardEntry.fromDoc).toList());
}
