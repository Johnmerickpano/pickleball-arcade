# Pickleball Arcade (Flutter + Flame + Firebase)

2.5D side-view arcade pickleball: 44 ft court left to right, 20 ft width drawn with a depth squeeze. Tap **VIEW** (top-right) during a match to switch to a first-person camera at your player's eyes, and back. You can play singles or doubles against the CPU offline, or online 1v1/2v2 through the Firebase free tier.

## Run it

This folder holds `lib/`, `test/`, the pubspec and the Firebase rules. Generate the platform folders once:

```bash
flutter create --platforms=android --org com.example .
flutter pub get
flutter test          # referee + trajectory tests (pure Dart)
flutter run
```

Then lock orientation in `android/app/src/main/AndroidManifest.xml`: copy `android:screenOrientation="sensorLandscape"` from `android_snippets/AndroidManifest_activity.xml` onto the MainActivity element. `main.dart` also forces landscape at runtime.

The CPU modes work with no Firebase setup. The online buttons stay greyed out until Firebase initializes.

## Firebase (free Spark plan)

1. Create a project and add an Android app with your package name. Put `google-services.json` in `android/app/` and apply the `com.google.gms.google-services` Gradle plugin (or run `flutterfire configure` and pass `DefaultFirebaseOptions.currentPlatform` in `lib/network/firebase_bootstrap.dart`).
2. Authentication: enable **Anonymous**.
3. Create a **Realtime Database** and deploy `database.rules.json`.
4. Create **Cloud Firestore** and deploy `firestore.rules`.

## Layout

```
lib/game/      Flame + pure rules (no Firebase imports)
  court_geometry.dart   feet-space court, kitchen and service-box tests
  match_referee.dart    strict rules: 2-bounce, NVZ volley, side-out, 0-0-2, win by 2
  ball_physics.dart     dt integrator + trajectory predictor (shared with AI)
  shot_planner.dart     solves launch velocity to a target, guarantees net clearance
  court_projection.dart feet -> screen (side view or first person)
  court_component.dart  CourtComponent + NetComponent
  player_component.dart PlayerComponent (foot hitbox, reach, swing anim)
  ball_component.dart   BallComponent (substepped physics, shadow, trail)
  ai_controller.dart    AiController (intercept prediction, obeys the same rules)
  pickleball_game.dart  FlameGame: joystick, serve/hit flow, rally loop, sync hooks
lib/network/   firebase_bootstrap, auth (anonymous), room_service (RTDB),
               match_sync (host/guest), leaderboard_service (Firestore)
lib/game/art/  character_art.dart: code-drawn players (one look per seat), paddle, ball
lib/ui/        arcade_theme.dart (colors, buttons, panels, logo, portraits), menus,
               lobby, leaderboard, HUD/controls/game-over overlays
```

## Controls

- **Joystick** (bottom-left): move. Its vertical tilt when you release a shot aims it toward the far or near sideline. In first person, stick up runs toward the net, stick left/right strafes, and left/right tilt aims.
- **SWING** (hold, then release): the ring fills over 0.8 s and sets power, from a soft deep shot to a hard flat drive. This button also serves.
- **DINK**: a soft drop into the opponent's kitchen.
- If you press a little early, the swing waits 0.25 s and connects as soon as the ball comes into reach.
- An orange ring at your feet means your foot hitbox is touching the kitchen. A volley from there is a fault.

## How the rules are enforced

The game reports four physical events: the serve hit, paddle contact, a bounce at (x, y), and the ball hitting the net. `MatchReferee` turns them into calls:

| Event | Rule |
|---|---|
| Serve bounce | Must land in the diagonal box. The kitchen line counts as a fault; the center, side and base lines count as in. |
| Paddle contact #2 / #3 without a bounce | Two-bounce rule fault |
| Volley with the foot hitbox touching the NVZ or its line | Kitchen fault |
| First bounce out, or on the hitter's own side | Out / net |
| Second bounce on one side | Fault against that side |

Only the serving team scores. In singles, the server stands on the right at an even score and on the left at an odd one. In doubles, games start at 0-0-2, the server and partner swap halves after each point, and the order is 1st server → 2nd server → side out. Games go to 11, win by 2.

## Play with friends on a hotspot (no internet)

Main menu, **WITH FRIENDS · HOTSPOT**. One phone turns on its hotspot and taps **HOST GAME**; friends connect to that hotspot, open the same screen and tap the game in the list (or type the host's address shown on its screen). The host's phone runs the match over a local TCP connection (port 47800) and announces itself with a UDP beacon (port 47801). These matches never count for the leaderboard. If a friend drops mid-match, the CPU takes over their seat.

Code: `lib/network/lan/` (protocol, host, client, discovery), `lib/ui/lan_lobby_screen.dart`, and the multicast lock in `MainActivity.kt` (some phones drop broadcast packets without it). Tests: `test/lan_test.dart` runs host and clients over real loopback sockets.

## Online: quick match and private rooms

**QUICK 1V1 / QUICK 2V2** join the oldest open public room in that mode, or open one and wait. Rooms are listed in the Realtime Database at `queue/{singles|doubles}/{code}` and removed when the match starts or the host drops. A full room starts by itself; the host can **START NOW** and let the CPU fill empty seats. If two players open rooms at the same moment, the newer one folds into the older one after a few seconds. **PRIVATE ROOM** is the room-code flow. Both count for the leaderboard.

Both online and hotspot matches go through `lib/network/match_link.dart` (`HostLink` / `GuestLink`), so the game sync code doesn't know which network it runs on.

## Online model

The host runs the only simulation and writes `rooms/{code}/state` at about 15 Hz. Each guest writes only `rooms/{code}/inputs/{seat}`, and hit presses are sent as increasing counters so they survive dropped packets. Guests extrapolate the ball between snapshots. The host can start with empty seats, and the CPU fills them. Leaderboard results count only for online matches.

**Bandwidth:** each snapshot is about 0.4 KB, so 15 Hz × 3 guests comes to about 18 KB/s. That's fine for casual play on the Spark plan's 10 GB/month. If you need to save more, lower `HostMatchSync.tick`.

## Next steps worth doing

- Client-side prediction for the guest's own player. Right now it moves on host snapshots, so it feels about 100–200 ms behind.
- Add the momentum rule: after a volley, a player can't carry into the kitchen.
- All art is drawn in code (`lib/game/art/character_art.dart`), so it stays sharp in both camera views. Characters and paddle designs live in `lib/game/art/skins.dart`; players pick theirs in the Locker, and the choice travels with them online and on a hotspot.
- Leaderboard writes come from the client, so the rules can only bound them. Move them to a Cloud Function if cheating matters (that needs the Blaze plan).
