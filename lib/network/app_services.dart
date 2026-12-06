import '../app/settings.dart';
import 'auth_service.dart';
import 'firebase_bootstrap.dart';
import 'leaderboard_service.dart';
import 'matchmaking_service.dart';
import 'room_service.dart';

/// Tiny service locator. Firebase-backed services are created lazily and only
/// when Firebase initialized, so offline play never touches them.
class AppServices {
  AppServices._();
  static final AppServices instance = AppServices._();

  bool get online => FirebaseBootstrap.ready;

  /// Saved on the phone, so it survives restarts.
  String get playerName => AppSettings.instance.playerName;
  set playerName(String v) => AppSettings.instance.playerName = v;

  /// Character + paddle as a network code, e.g. "blaze.inferno".
  String get playerKit => AppSettings.instance.kit.encode();

  late final AuthService auth = AuthService();
  late final RoomService rooms = RoomService();
  late final LeaderboardService leaderboard = LeaderboardService();
  late final MatchmakingService matchmaking = MatchmakingService(rooms: rooms);
}
