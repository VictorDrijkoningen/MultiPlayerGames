import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';

import 'package:multi_player_games/games/dots_and_boxes/dots_and_boxes_game.dart';
import 'package:multi_player_games/games/game_registry.dart';

void main() {
  DotsAndBoxesGame newGame() {
    final game = DotsAndBoxesGame(playerCount: 2);
    game.reset();
    return game;
  }

  void tapEdge(DotsAndBoxesGame game, int edge) {
    game.tapAt(game.edgeCenter(edge));
  }

  test('claiming a line passes the turn', () {
    final game = newGame();
    tapEdge(game, 10);
    expect(game.edgeOwner(10), 1);
    expect(game.turnPlayer.value, 2);
    expect(game.score.value, {1: 0, 2: 0});
  });

  test('tapping empty space does nothing', () {
    final game = newGame();
    game.tapAt(Vector2(5, 5));
    expect(game.turnPlayer.value, 1);
    expect(game.edgeOwner(10), 0);
  });

  test('completing a box scores and keeps the turn', () {
    final game = newGame();
    // Edges of box (0,0), derived from the current grid geometry so the
    // test keeps working when the board size changes.
    final horizontalCount =
        (DotsAndBoxesGame.boxRows + 1) * DotsAndBoxesGame.boxCols;
    final boxZeroEdges = {
      0, // top
      DotsAndBoxesGame.boxCols, // bottom
      horizontalCount, // left
      horizontalCount + 1, // right
    };
    final top = 0;
    final bottom = DotsAndBoxesGame.boxCols;
    final left = horizontalCount;
    final right = horizontalCount + 1;
    final safe = [
      for (var e = 0; e < DotsAndBoxesGame.edgeCount; e++)
        if (!boxZeroEdges.contains(e)) e,
    ].take(4).toList();

    tapEdge(game, top); // P1: top of box 0
    tapEdge(game, safe[0]); // P2
    tapEdge(game, left); // P1: left of box 0
    tapEdge(game, safe[1]); // P2
    tapEdge(game, bottom); // P1: bottom of box 0
    tapEdge(game, safe[2]); // P2
    expect(game.turnPlayer.value, 1);

    tapEdge(game, right); // P1: right of box 0, completes it
    expect(game.boxOwner(0), 1);
    expect(game.score.value[1], 1);
    expect(game.turnPlayer.value, 1); // another turn for claiming
  });

  test('a full board ends the game with every box claimed', () {
    final game = newGame();
    var guard = 0;
    while (!game.roundOver.value && guard++ < 200) {
      for (var e = 0; e < DotsAndBoxesGame.edgeCount; e++) {
        if (game.edgeOwner(e) == 0) {
          tapEdge(game, e);
          break;
        }
      }
    }
    expect(game.roundOver.value, isTrue);
    for (var b = 0; b < DotsAndBoxesGame.boxCount; b++) {
      expect(game.boxOwner(b), isNot(0));
    }
    expect(
      game.score.value.values.reduce((a, b) => a + b),
      DotsAndBoxesGame.boxCount,
    );

    // The winner matches the scores (or it is a draw).
    final scores = game.score.value;
    final best = scores.values.reduce((a, b) => a > b ? a : b);
    final leaders = scores.entries
        .where((e) => e.value == best)
        .map((e) => e.key)
        .toList();
    expect(game.roundWinner.value,
        leaders.length == 1 ? leaders.single : isNull);

    // A fresh game starts after the result pause.
    for (var i = 0; i < 200 && game.roundOver.value; i++) {
      game.update(1 / 60);
    }
    expect(game.roundOver.value, isFalse);
    expect(game.score.value, {1: 0, 2: 0});
  });

  test('dots and boxes appears in the registry for 2-4 players only', () {
    final game =
        gameRegistry.firstWhere((g) => g.id == 'dots_and_boxes');
    expect(game.supportsPlayerCount(1), isFalse);
    expect(game.supportsPlayerCount(2), isTrue);
    expect(game.supportsPlayerCount(4), isTrue);
    expect(game.instructions(2), isNotEmpty);
  });
}
