import 'package:material_ui/material_ui.dart';

import '../screens/golf_screen.dart';
import '../screens/pool_screen.dart';

/// A game that can appear in the game hub.
class GameDefinition {
  const GameDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.minPlayers,
    required this.maxPlayers,
    required this.instructions,
    required this.instructionsImage,
    required this.builder,
  });

  final String id;
  final String title;
  final String description;

  /// Inclusive range of player counts this game supports. The hub only
  /// offers a game when minPlayers <= selectedCount <= maxPlayers.
  final int minPlayers;
  final int maxPlayers;

  /// How-to-play text shown on the instructions screen; varies with the
  /// number of players selected on the main menu.
  final String Function(int playerCount) instructions;

  /// Asset path of the instruction picture shown on the instructions
  /// screen (e.g. assets/images/instructions/pool.png).
  final String instructionsImage;

  /// Builds the screen that hosts the game.
  final Widget Function(BuildContext context, int playerCount) builder;

  bool supportsPlayerCount(int count) =>
      count >= minPlayers && count <= maxPlayers;
}

String _poolInstructions(int playerCount) {
  final colorText = switch (playerCount) {
    1 => 'Play solo: pot the balls using the white cue ball.',
    2 => 'Player 1 plays the red balls, player 2 the yellow ones.',
    3 => 'Each player has their own colour: red, yellow and blue.',
    _ => 'Each player has their own colour: red, yellow, blue and purple.',
  };
  return 'Press the white cue ball, drag away from where you want to '
      'shoot, and release. The further you drag, the harder the shot.\n\n'
      '$colorText Take turns shooting. Everyone can aim at the same time '
      'on a shared screen.\n\nThe table walls keep every ball in play; '
      'friction brings them to a stop on their own.';
}

String _golfInstructions(int playerCount) {
  final colourText = playerCount <= 2
      ? 'Player 1 plays red, player 2 yellow.'
      : 'Each player has their own colour: red, yellow, blue'
          '${playerCount >= 4 ? ' and purple' : ' and blue'}.';
  return 'Everyone starts from the same tee. Press your ball, drag away '
      'from where you want to putt, and release. The further you drag, '
      'the harder the putt.\n\n'
      '$colourText Take turns — the next player tees off once the ball '
      'in play comes to a stop. Everyone can aim at the same time on a '
      'shared screen.\n\n'
      'Fewest strokes to sink every ball wins. Fast balls roll over the '
      'hole; slow ones drop in. Sand slows your ball down.';
}

/// All games available in the app. Add new games here.
final List<GameDefinition> gameRegistry = [
  GameDefinition(
    id: 'pool',
    title: 'Pool',
    description: 'Sink the balls on a shared table.',
    minPlayers: 1,
    maxPlayers: 4,
    instructions: _poolInstructions,
    instructionsImage: 'assets/images/instructions/pool.png',
    builder: (_, playerCount) => PoolScreen(playerCount: playerCount),
  ),
  GameDefinition(
    id: 'golf',
    title: 'Golf',
    description: 'Take turns putting through the course.',
    minPlayers: 2,
    maxPlayers: 4,
    instructions: _golfInstructions,
    instructionsImage: 'assets/images/instructions/golf.png',
    builder: (_, playerCount) => GolfScreen(playerCount: playerCount),
  ),
];
