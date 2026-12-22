import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game_hub_screen.dart';
import 'settings_screen.dart';

/// Entry screen: choose how many players share this device, or open settings.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  /// Any asset matching this prefix + .png is a menu background candidate.
  static const _backgroundPrefix = 'assets/images/menu_background_';

  late final Future<String?> _background = _pickRandomBackground();

  /// Randomly picks one of the assets/images/menu_background_*.png assets.
  /// The list comes from the asset manifest, so new backgrounds only need
  /// to be dropped into assets/images/.
  Future<String?> _pickRandomBackground() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final candidates = manifest
          .listAssets()
          .where((a) => a.startsWith(_backgroundPrefix) && a.endsWith('.png'))
          .toList();
      if (candidates.isEmpty) return null;
      return candidates[Random().nextInt(candidates.length)];
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Random menu background. Falls back to the gradient while the
          // list loads, when it is empty, or when the asset is unreadable.
          FutureBuilder<String?>(
            future: _background,
            builder: (context, snapshot) {
              final asset = snapshot.data;
              if (asset == null) return const _FallbackBackground();
              return Image.asset(
                asset,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const _FallbackBackground(),
              );
            },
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
        builder: (_) => GameHubScreen(playerCount: playerCount),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }
}

/// Gradient background used while no menu background asset is available.
class _FallbackBackground extends StatelessWidget {
  const _FallbackBackground();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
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
    );
  }
}
