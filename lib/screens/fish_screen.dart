import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../games/fish/fish_game.dart';
import '../player_colors.dart';

/// Hosts the Flame [FishGame] for the chosen number of players.
///
/// Like the other games, the playfield is landscape-oriented, so phones
/// and tablets are locked to landscape while this screen is open (no-op
/// on desktop); the main menu keeps free rotation.
class FishScreen extends StatefulWidget {
  const FishScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  State<FishScreen> createState() => _FishScreenState();
}

class _FishScreenState extends State<FishScreen> {
  late final FishGame _game = FishGame(playerCount: widget.playerCount);

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // No top bar: the game fills the whole screen. The actions from the
      // old app bar float over the game in the top corners instead, the
      // score floats in the bottom-left.
      body: ColoredBox(
        color: FishPalette.background,
        child: Stack(
          children: [
            Positioned.fill(child: GameWidget(game: _game)),
            // Floating controls stay upright in screen space.
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: _FloatingIconButton(
                  icon: Icons.arrow_back,
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: _FloatingIconButton(
                  icon: Icons.replay_outlined,
                  tooltip: 'New round',
                  onPressed: _game.newRound,
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _ScoreBar(game: _game),
                ),
              ),
            ),
            // Winner banner / start hint, centered, never blocking taps.
            SafeArea(
              child: Center(
                child: IgnorePointer(
                  child: ValueListenableBuilder<int?>(
                    valueListenable: _game.roundWinner,
                    builder: (context, winner, _) {
                      if (winner != null) {
                        return _Banner('Player $winner wins the round!');
                      }
                      return ValueListenableBuilder<bool>(
                        valueListenable: _game.started,
                        builder: (context, isStarted, _) =>
                            isStarted ? const SizedBox.shrink() : const _Banner("Tap your colour's zone to flap"),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small circular button that floats over the game surface.
class _FloatingIconButton extends StatelessWidget {
  const _FloatingIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Material(
        color: Colors.black.withValues(alpha: 0.35),
        shape: const CircleBorder(),
        child: IconButton(
          icon: Icon(icon, color: Colors.white),
          tooltip: tooltip,
          onPressed: onPressed,
        ),
      ),
    );
  }
}

/// Live score (corals passed), one colored dot per player.
class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.game});

  final FishGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<int, int>>(
      valueListenable: game.score,
      builder: (context, score, _) {
        return Material(
          color: Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var p = 1; p <= game.playerCount; p++) ...[
                  if (p > 1) const SizedBox(width: 24),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: PlayerColors.of(p),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${score[p] ?? 0}',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Translucent centered pill with a short message.
class _Banner extends StatelessWidget {
  const _Banner(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
