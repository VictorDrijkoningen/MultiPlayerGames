import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';

import 'package:multi_player_games/games/pool/pool_game.dart';

/// Rolls [ball] into a pocket and steps the game until it is potted.
void potBall(PoolGame game, Ball ball) {
  final pocket = PoolGame.pockets.first;
  ball.center = pocket + Vector2(22, 22);
  ball.velocity = -Vector2(22, 22).normalized() * 200;
  for (var i = 0; i < 60 && !ball.potted; i++) {
    game.update(1 / 60);
  }
  expect(ball.potted, isTrue, reason: 'ball should have been potted');
}

void main() {
  test('clearing your color wins when the rack has no 8-ball', () {
    final game = PoolGame(playerCount: 3);
    game.rack();
    final blues =
        game.balls.where((b) => b.type == BallType.blue).toList();
    expect(blues.length, 5);
    for (final ball in blues) {
      potBall(game, ball);
    }
    expect(game.winPlayer.value, 3);
    expect(game.canShoot, isFalse); // the pop-up blocks shooting

    // The pop-up hides after its timer; the table is NOT reset.
    final ballCount = game.balls.length;
    for (var i = 0; i < 240; i++) {
      game.update(1 / 60);
    }
    expect(game.winPlayer.value, isNull);
    expect(game.balls.length, ballCount);
    expect(game.canShoot, isTrue); // play can continue
  });

  test('the 8-ball must also be potted when the rack has one', () {
    final game = PoolGame(playerCount: 2);
    game.rack();
    for (final ball
        in game.balls.where((b) => b.type == BallType.red).toList()) {
      potBall(game, ball);
    }
    expect(game.winPlayer.value, isNull); // 8-ball still on the table

    potBall(game, game.balls.firstWhere((b) => b.type == BallType.eight));
    expect(game.winPlayer.value, 1);
  });

  test('solo play wins when every object ball is potted', () {
    final game = PoolGame(playerCount: 1);
    game.rack();
    for (final ball
        in game.balls.where((b) => b.type != BallType.cue).toList()) {
      potBall(game, ball);
    }
    expect(game.winPlayer.value, 1);
  });

  test('the table is not automatically reset when all balls are potted',
      () {
    final game = PoolGame(playerCount: 2);
    game.rack();
    final cue = game.cueBall;
    for (final ball
        in game.balls.where((b) => b.type != BallType.cue).toList()) {
      potBall(game, ball);
    }
    for (var i = 0; i < 120; i++) {
      game.update(1 / 60);
    }
    expect(identical(game.cueBall, cue), isTrue); // no fresh rack
    expect(
      game.balls.where((b) => b.type != BallType.cue).every((b) => b.potted),
      isTrue,
    );
  });
}
