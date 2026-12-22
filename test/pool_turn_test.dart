import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';

import 'package:multiplayer_games/games/pool/pool_game.dart';

/// A ball resting just outside [PoolGame.pockets.first], close enough to
/// be potted within one update by a slow roll towards the pocket.
Ball _ballByPocket(PoolGame game, BallType type) {
  final ball = game.balls.firstWhere((b) => b.type == type);
  final pocket = PoolGame.pockets.first;
  final offset = Vector2(22, 22); // ~31 units away: just outside the pocket
  ball.center = pocket + offset;
  ball.velocity = -offset.normalized() * 200;
  return ball;
}

/// Starts a real shot with the cue ball, stops the cue, then pots [type].
/// Returns the game after the table has come to rest again.
PoolGame _potDuringShot(BallType type) {
  final game = PoolGame(playerCount: 2);
  game.rack();

  game.shoot(Vector2(300, 0));
  game.update(1 / 60); // the shot is in progress
  game.cueBall!.velocity = Vector2.zero();

  final ball = _ballByPocket(game, type);
  for (var i = 0; i < 60 && !ball.potted; i++) {
    game.update(1 / 60);
  }
  expect(ball.potted, isTrue, reason: '$type ball should have been potted');

  for (var i = 0; i < 10; i++) {
    game.update(1 / 60);
  }
  return game;
}

void main() {
  test('potting an opponent ball passes the turn', () {
    final game = _potDuringShot(BallType.yellow); // player 2's ball
    expect(game.turnPlayer.value, 2);
  });

  test('potting your own ball keeps the turn', () {
    final game = _potDuringShot(BallType.red); // player 1's ball
    expect(game.turnPlayer.value, 1);
  });

  test('a shot with no pot passes the turn', () {
    final game = PoolGame(playerCount: 2);
    game.rack();
    game.shoot(Vector2(300, 0));
    game.update(1 / 60);
    game.cueBall!.velocity = Vector2.zero();
    game.update(1 / 60);
    expect(game.turnPlayer.value, 2);
  });

  test('opponent ball potted within a single frame still passes the turn', () {
    final game = PoolGame(playerCount: 2);
    game.rack();
    // A near-stationary cue shot: it stops in the first substep, and the
    // ball by the pocket drops in during the same update.
    game.shoot(Vector2(5, 0));
    final ball = _ballByPocket(game, BallType.yellow);
    game.update(1 / 60);
    expect(ball.potted, isTrue);
    expect(game.turnPlayer.value, 2);
  });

  test('own ball potted within a single frame keeps the turn', () {
    final game = PoolGame(playerCount: 2);
    game.rack();
    game.shoot(Vector2(5, 0));
    final ball = _ballByPocket(game, BallType.red);
    game.update(1 / 60);
    expect(ball.potted, isTrue);
    expect(game.turnPlayer.value, 1);
  });
}
