import 'package:flutter_test/flutter_test.dart';
import 'package:pickleball_arcade/game/court_geometry.dart';
import 'package:pickleball_arcade/game/match_referee.dart';

void main() {
  group('serve', () {
    test(
        'singles serve from right at even score must land diagonally past the kitchen',
        () {
      final r = MatchReferee(doubles: false);
      expect(r.serveSide, CourtSide.right);
      r.onServeHit();
      // Team A right = near half (y 10..20); diagonal box on B = far half (y 0..10).
      expect(r.onBounce(35, 5), isNull);
    });

    test('serve landing on the kitchen line is a fault', () {
      final r = MatchReferee(doubles: false)..onServeHit();
      final f = r.onBounce(Court.kitchenLineX(Team.b), 5);
      expect(f?.type, FaultType.serviceBox);
      expect(r.lastOutcome, RallyOutcome.sideOut);
    });

    test('serve into the wrong half is a fault', () {
      final r = MatchReferee(doubles: false)..onServeHit();
      expect(r.onBounce(35, 15)?.type, FaultType.serviceBox);
    });
  });

  group('two-bounce rule', () {
    test('receiver volleying the serve faults', () {
      final r = MatchReferee(doubles: false)..onServeHit();
      expect(r.onPaddleHit(Team.b, footInKitchen: false)?.type,
          FaultType.twoBounce);
    });

    test('server volleying the return faults', () {
      final r = MatchReferee(doubles: false)..onServeHit();
      r.onBounce(35, 5);
      expect(r.onPaddleHit(Team.b, footInKitchen: false), isNull);
      expect(r.onPaddleHit(Team.a, footInKitchen: false)?.type,
          FaultType.twoBounce);
    });

    test('volleys are legal from the fourth contact', () {
      final r = MatchReferee(doubles: false)..onServeHit();
      r.onBounce(35, 5);
      r.onPaddleHit(Team.b, footInKitchen: false);
      r.onBounce(8, 10);
      r.onPaddleHit(Team.a, footInKitchen: false);
      expect(r.volleyAllowed, isTrue);
      expect(r.onPaddleHit(Team.b, footInKitchen: false), isNull);
    });
  });

  test('volley with a foot in the kitchen faults; ground stroke there is legal',
      () {
    MatchReferee rallyToFourth() {
      final r = MatchReferee(doubles: false)..onServeHit();
      r.onBounce(35, 5);
      r.onPaddleHit(Team.b, footInKitchen: false);
      r.onBounce(8, 10);
      r.onPaddleHit(Team.a, footInKitchen: false);
      return r;
    }

    expect(rallyToFourth().onPaddleHit(Team.b, footInKitchen: true)?.type,
        FaultType.kitchenVolley);

    final r = rallyToFourth()..onBounce(25, 10);
    expect(r.onPaddleHit(Team.b, footInKitchen: true), isNull);
  });

  test('kitchen foot hitbox counts the line', () {
    expect(Court.footInKitchen(Team.a, 14.5), isTrue); // edge touches x=15
    expect(Court.footInKitchen(Team.a, 14.4), isFalse);
    expect(Court.footInKitchen(Team.b, 29.5), isTrue);
  });

  test('out, net and double-bounce faults go against the right team', () {
    var r = MatchReferee(doubles: false)..onServeHit();
    r.onBounce(35, 5);
    r.onPaddleHit(Team.b, footInKitchen: false);
    expect(r.onBounce(-1, 10)?.against, Team.b);

    r = MatchReferee(doubles: false)..onServeHit();
    expect(r.onNet()?.against, Team.a);

    r = MatchReferee(doubles: false)..onServeHit();
    r.onBounce(35, 5);
    final f = r.onBounce(37, 5);
    expect(f?.type, FaultType.doubleBounce);
    expect(f?.against, Team.b);
    expect(r.scoreOf(Team.a), 1);
  });

  group('scoring', () {
    void serverWinsRally(MatchReferee r) {
      r.onServeHit();
      r.onBounce(35, r.serveSide == CourtSide.right ? 5 : 15);
      r.onBounce(36, 5); // receiver fails
      if (r.phase == RallyPhase.pointOver) r.beginNextRally();
    }

    test(
        'only the serving side scores; singles side switches with score parity',
        () {
      final r = MatchReferee(doubles: false);
      serverWinsRally(r);
      expect(r.scoreOf(Team.a), 1);
      expect(r.serveSide, CourtSide.left);
    });

    test('game to 11, win by 2', () {
      final r = MatchReferee(doubles: false);
      r.score[0] = 10;
      r.score[1] = 10;
      serverWinsRally(r);
      expect(r.phase, isNot(RallyPhase.gameOver));
      serverWinsRally(r);
      expect(r.phase, RallyPhase.gameOver);
      expect(r.winner, Team.a);
    });

    test('doubles starts 0-0-2, then side-out goes to opponents\' first server',
        () {
      final r = MatchReferee(doubles: true);
      expect(r.scoreCall, '0-0-2');
      r.onServeHit();
      r.onNet();
      expect(r.lastOutcome, RallyOutcome.sideOut);
      r.beginNextRally();
      expect(r.servingTeam, Team.b);
      expect(r.serverNumber, 1);

      r.onServeHit();
      r.onNet();
      expect(r.lastOutcome, RallyOutcome.secondServer);
      r.beginNextRally();
      expect(r.servingTeam, Team.b);
      expect(r.serverNumber, 2);
    });

    test('doubles: server and partner swap halves after a point', () {
      final r = MatchReferee(doubles: true);
      final server = r.serverSlot;
      expect(r.sideOfSlot(Team.a, server), CourtSide.right);
      serverWinsRally(r);
      expect(r.serverSlot, server);
      expect(r.sideOfSlot(Team.a, server), CourtSide.left);
    });
  });

  test('snapshot round-trip', () {
    final a = MatchReferee(doubles: true)..onServeHit();
    a.onNet();
    final b = MatchReferee(doubles: true)..restore(a.toJson());
    expect(b.toJson(), a.toJson());
  });
}
