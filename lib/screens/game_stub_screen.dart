import 'package:material_ui/material_ui.dart';

/// Placeholder for the post-selection flow. The game hub (pool, golf, ...)
/// will replace this once Flame is wired in.
class GameStubScreen extends StatelessWidget {
  const GameStubScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('$playerCount-player game')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.sports_esports_outlined,
              size: 72,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Game hub placeholder',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Selected: $playerCount player(s).\n'
              'Pool and golf will live here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
