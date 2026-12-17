import 'package:material_ui/material_ui.dart';

import '../games/game_registry.dart';
import 'game_instructions_screen.dart';

/// Lists the games that support the number of players chosen on the
/// main menu. Games appear as near-square tiles in a wrapping grid, so
/// the screen fills naturally on phones, tablets and desktops. Tapping
/// a game opens its screen.
class GameHubScreen extends StatelessWidget {
  const GameHubScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final available =
        gameRegistry.where((g) => g.supportsPlayerCount(playerCount)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '$playerCount player${playerCount == 1 ? '' : 's'} — choose a game',
        ),
      ),
      body: available.isEmpty
          ? Center(
              child: Text(
                'No games for this player count yet.',
                style: theme.textTheme.bodyLarge,
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220, // tiles are near-square up to here
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 0.95,
              ),
              itemCount: available.length,
              itemBuilder: (context, index) =>
                  _GameCard(game: available[index], playerCount: playerCount),
            ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.playerCount});

  final GameDefinition game;
  final int playerCount;

  IconData get _icon => switch (game.id) {
        'pool' => Icons.radio_button_checked_outlined,
        'golf' => Icons.golf_course_outlined,
        _ => Icons.sports_esports_outlined,
      };

  String get _playerRange {
    final players = game.minPlayers == game.maxPlayers
        ? '${game.minPlayers}'
        : '${game.minPlayers}–${game.maxPlayers}';
    return '$players player${game.maxPlayers == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => GameInstructionsScreen(
              game: game,
              playerCount: playerCount,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_icon, size: 48),
              const SizedBox(height: 8),
              Text(
                game.title,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 2),
              Text(
                _playerRange,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              Flexible(
                child: Text(
                  game.description,
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
