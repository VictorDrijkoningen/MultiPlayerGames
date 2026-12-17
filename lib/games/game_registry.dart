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
    required this.builder,
  });

  final String id;
  final String title;
  final String description;

  /// Inclusive range of player counts this game supports. The hub only
  /// offers a game when minPlayers <= selectedCount <= maxPlayers.
  final int minPlayers;
  final int maxPlayers;

  /// Builds the screen that hosts the game.
  final Widget Function(BuildContext context, int playerCount) builder;

  bool supportsPlayerCount(int count) =>
      count >= minPlayers && count <= maxPlayers;
}

/// All games available in the app. Add new games here.
final List<GameDefinition> gameRegistry = [
  GameDefinition(
    id: 'pool',
    title: 'Pool',
    description: 'Sink the balls on a shared table.',
    minPlayers: 1,
    maxPlayers: 4,
    builder: (_, playerCount) => PoolScreen(playerCount: playerCount),
  ),
  GameDefinition(
    id: 'golf',
    title: 'Golf',
    description: 'Take turns putting through the course. (Coming soon)',
    minPlayers: 2,
    maxPlayers: 4,
    builder: (_, playerCount) => GolfScreen(playerCount: playerCount),
  ),
];
