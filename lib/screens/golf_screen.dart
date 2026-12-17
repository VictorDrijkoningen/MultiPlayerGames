import 'package:material_ui/material_ui.dart';

/// Placeholder screen until the golf game exists. Registered in the game
/// registry with a 2-4 player range so the hub's filtering is exercised.
class GolfScreen extends StatelessWidget {
  const GolfScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Golf · $playerCount player${playerCount == 1 ? '' : 's'}'),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.golf_course_outlined,
              size: 72,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text('Coming soon', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'The golf course is still under construction.',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
