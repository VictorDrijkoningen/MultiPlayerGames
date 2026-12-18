import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../games/golf/golf_game.dart';
import '../player_colors.dart';

/// Hosts the Flame [GolfGame] for the chosen number of players.
///
/// Like the pool table, the course is landscape-oriented, so phones and
/// tablets are locked to landscape while this screen is open (no-op on
/// desktop); the main menu keeps free rotation.
class GolfScreen extends StatefulWidget {
  const GolfScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  State<GolfScreen> createState() => _GolfScreenState();
}

class _GolfScreenState extends State<GolfScreen> {
  late final GolfGame _game = GolfGame(playerCount: widget.playerCount);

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
      // old app bar float over the course in the top corners instead, and
      // the stroke counts float in the bottom-left.
      body: ColoredBox(
        color: GolfPalette.background,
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
                  tooltip: 'New course',
                  onPressed: _game.newCourse,
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _StrokeBar(game: _game),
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

/// Live stroke counts, one colored dot per player, floating over the course.
class _StrokeBar extends StatelessWidget {
  const _StrokeBar({required this.game});

  final GolfGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<int, int>>(
      valueListenable: game.strokes,
      builder: (context, strokes, _) {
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
                    '${strokes[p] ?? 0}',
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
