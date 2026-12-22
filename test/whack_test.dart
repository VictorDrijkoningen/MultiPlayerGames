import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';

import 'package:multiplayer_games/games/game_registry.dart';
import 'package:multiplayer_games/games/whack/whack_game.dart';

void main() {
  test('grid has 3x4 slots inside the viewport', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    expect(WhackGame.slotCount, 12);
    for (var s = 0; s < WhackGame.slotCount; s++) {
      final c = game.slotCenter(s);
      expect(c.x, inInclusiveRange(0, WhackGame.viewportWidth));
      expect(c.y, inInclusiveRange(0, WhackGame.viewportHeight));
    }
  });

  test('pressing a mole scores for the headband color owner', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    game.reset();
    game.update(1 / 60); // first mole spawns immediately
    expect(game.moles.length, 1);

    final mole = game.moles.single;
    game.pressAt(mole.center);
    expect(game.score.value[mole.player], 1);
    expect(game.moles, isEmpty);
  });

  test('pressing empty grass scores nothing', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    game.reset();
    game.update(1 / 60);
    expect(game.moles.length, 1);
    game.pressAt(Vector2(5, 5)); // far from the spawned mole
    expect(game.score.value.values.reduce((a, b) => a + b), 0);
  });

  test('moles duck back down if not pressed in time', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    game.reset();
    game.update(1 / 60);
    expect(game.moles, isNotEmpty);
    for (var i = 0; i < 120; i++) {
      game.update(1 / 60);
    }
    // New moles keep spawning, but none survives longer than moleUpTime.
    for (final mole in game.moles) {
      expect(mole.timeLeft, lessThanOrEqualTo(WhackGame.moleUpTime));
    }
  });

  test('reset clears moles and score', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    game.reset();
    game.update(1 / 60);
    final mole = game.moles.single;
    game.pressAt(mole.center);
    game.reset();
    expect(game.moles, isEmpty);
    expect(game.score.value, {1: 0, 2: 0});
  });

  test('whack game appears in the registry for 2-4 players only', () {
    final whack = gameRegistry.firstWhere((g) => g.id == 'whack');
    expect(whack.supportsPlayerCount(1), isFalse);
    expect(whack.supportsPlayerCount(2), isTrue);
    expect(whack.supportsPlayerCount(4), isTrue);
    expect(whack.instructions(2), isNot(whack.instructions(4)));
  });

  /// Steps [game] in 1/60s frames until [predicate] holds or [maxFrames]
  /// is exceeded, calling [onFrame] after each frame if given.
  void runUntil(WhackGame game, bool Function() predicate,
      {int maxFrames = 3000, void Function(WhackGame)? onFrame}) {
    for (var i = 0; i < maxFrames && !predicate(); i++) {
      game.update(1 / 60);
      onFrame?.call(game);
    }
  }

  test('round lasts 20 seconds and counts down', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    game.reset();
    expect(game.secondsLeft.value, 20);
    runUntil(game, () => game.secondsLeft.value == 19, maxFrames: 90);
    expect(game.secondsLeft.value, 19);
    runUntil(game, () => game.roundOver.value);
    expect(game.roundOver.value, isTrue);
    expect(game.moles, isEmpty); // field cleared for the result
  });

  test('highest scorer wins the round', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    game.reset();
    game.update(1 / 60);
    final mole = game.moles.single;
    game.pressAt(mole.center); // scores for the mole's owner
    runUntil(game, () => game.roundOver.value);
    expect(game.roundWinner.value, mole.player);
  });

  test('tied scores are a draw', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    game.reset();
    runUntil(game, () => game.roundOver.value); // nobody scores
    expect(game.roundWinner.value, isNull);
  });

  test('a new round starts automatically after the result', () {
    final game = WhackGame(playerCount: 2, seed: 3);
    game.reset();
    runUntil(game, () => game.roundOver.value);
    runUntil(game, () => !game.roundOver.value);
    expect(game.roundOver.value, isFalse);
    expect(game.secondsLeft.value, 20);
    expect(game.score.value, {1: 0, 2: 0});
  });

  test('every player gets equal spawn chances within one mole', () {
    for (final players in [2, 3, 4]) {
      final game = WhackGame(playerCount: players, seed: 7);
      game.reset();
      final counts = {for (var p = 1; p <= players; p++) p: 0};
      final seen = <Mole>{};
      runUntil(game, () => game.roundOver.value, onFrame: (g) {
        for (final mole in g.moles) {
          if (seen.add(mole)) counts[mole.player] = counts[mole.player]! + 1;
        }
      });
      final values = counts.values.toList();
      expect(
        values.reduce(math.max) - values.reduce(math.min),
        lessThanOrEqualTo(1),
        reason: '$players players: $counts',
      );
    }
  });
}
