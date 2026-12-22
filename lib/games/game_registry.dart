import 'package:material_ui/material_ui.dart';

import '../screens/fish_screen.dart';
import '../screens/dots_and_boxes_screen.dart';
import '../screens/golf_screen.dart';
import '../screens/pool_screen.dart';
import '../screens/whack_screen.dart';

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
    2 => 'Player 1 plays the red balls, player 2 the yellow ones. Take turns shooting.',
    3 => 'Each player has their own colour: red, yellow and blue. Take turns shooting.',
    _ => 'Each player has their own colour: red, yellow, blue and purple. Take turns shooting.',
  };
  return 'Press the white cue ball, drag away from where you want to '
      'shoot, and release. The further you drag, the harder the shot.\n\n'
      '$colorText';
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

String _fishInstructions(int playerCount) {
  final zoneText = playerCount == 2
      ? 'The tap zones are marked with red and yellow on the seabed.'
      : 'The tap zones are marked with the player colours on the seabed.';
  return 'All fish swim together, and the rightmost fish leads the race '
      'from the middle of the screen. Tap your colour\'s zone to flap '
      'upwards; gravity constantly pulls you down.\n\n'
      'Dodge the coral columns, the orange fish, and each other: bumping '
      'into anything makes you stumble and drop back. When the leader '
      'stumbles, the '
      'whole race slows down and everyone catches up — the lead is only '
      'safe while you swim clean. Once your fish is pushed off the '
      'screen, you are out.\n\n'
      '$zoneText Last fish swimming wins the round.';
}

String _whackInstructions(int playerCount) {
  final colorText = switch (playerCount) {
    2 => 'Player 1\'s moles wear red headbands, player 2\'s wear yellow.',
    3 => 'Each player\'s moles wear their own color: red, yellow and blue.',
    _ => 'Each player\'s moles wear their own color: red, yellow, blue and purple.',
  };
  return 'Moles pop up in the grid of holes and duck back down if you are '
      'too slow. Tap a mole to whack it: the player whose color the '
      'headband shows gets 1 point.\n\n'
      '$colorText Every mole you tap scores for its owner, so pick your '
      'targets carefully. Rounds last 20 seconds — the highest score '
      'wins!';
}

String _dotsAndBoxesInstructions(int playerCount) {
  final colorText = switch (playerCount) {
    2 => 'Player 1 draws red lines, player 2 draws yellow lines.',
    3 => 'Each player draws in their own color: red, yellow and blue.',
    _ => 'Each player draws in their own color: red, yellow, blue and purple.',
  };
  return 'Players take turns tapping a line between two neighbouring dots. '
      'Complete the fourth side of a box to claim it: you get 1 point per '
      'box and take another turn.\n\n'
      '$colorText When every box is claimed, the player with the most '
      'boxes wins.';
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
  GameDefinition(
    id: 'fish',
    title: 'Fish Flap',
    description: 'Flap against the current — last fish swimming wins.',
    minPlayers: 2,
    maxPlayers: 4,
    instructions: _fishInstructions,
    instructionsImage: 'assets/images/instructions/fish.png',
    builder: (_, playerCount) => FishScreen(playerCount: playerCount),
  ),
  GameDefinition(
    id: 'whack',
    title: 'Whack-a-Mole',
    description: 'Tap the moles wearing your color.',
    minPlayers: 2,
    maxPlayers: 4,
    instructions: _whackInstructions,
    instructionsImage: 'assets/images/instructions/whack.png',
    builder: (_, playerCount) => WhackScreen(playerCount: playerCount),
  ),
  GameDefinition(
    id: 'dots_and_boxes',
    title: 'Dots and Boxes',
    description: 'Connect the dots and claim the boxes.',
    minPlayers: 2,
    maxPlayers: 4,
    instructions: _dotsAndBoxesInstructions,
    instructionsImage: 'assets/images/instructions/dots_and_boxes.png',
    builder: (_, playerCount) =>
        DotsAndBoxesScreen(playerCount: playerCount),
  ),
];
