import 'package:material_ui/material_ui.dart';

import 'game_stub_screen.dart';
import 'settings_screen.dart';

/// Entry screen: choose how many players share this device, or open settings.
class MainMenuScreen extends StatelessWidget {
  const MainMenuScreen({super.key});

  static const _assetPath = 'assets/images/menu_background.png';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Dummy background. errorBuilder keeps the app usable while
          // assets/images/menu_background.png is not yet in place.
          Image.asset(
            _assetPath,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF0D4760),
                    const Color(0xFF081226),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'MultiPlayerGames',
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'How many players on this device?',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 32),
                    for (final players in const [1, 2, 3, 4]) ...[
                      SizedBox(
                        width: 280,
                        height: 56,
                        child: FilledButton.tonal(
                          onPressed: () => _startGame(context, players),
                          child: Text(
                            players == 1 ? '1 player' : '$players players',
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: () => _openSettings(context),
                      icon: const Icon(Icons.settings_outlined),
                      label: const Text('Settings'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _startGame(BuildContext context, int playerCount) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameStubScreen(playerCount: playerCount),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }
}
