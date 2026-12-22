import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../games/pool/pool_game.dart';

/// Hosts the Flame [PoolGame] for the chosen number of players.
///
/// The table is landscape-oriented, so phones and tablets are locked to
/// landscape while this screen is open (no-op on desktop); the main menu
/// keeps free rotation.
class PoolScreen extends StatefulWidget {
  const PoolScreen({super.key, required this.playerCount});

  final int playerCount;

  @override
  State<PoolScreen> createState() => _PoolScreenState();
}

class _PoolScreenState extends State<PoolScreen> {
  late final PoolGame _game = PoolGame(playerCount: widget.playerCount);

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
      // old app bar float over the table in the top corners instead. The
      // game itself paints the background in the current player's color.
      body: ColoredBox(
        color: PoolPalette.background,
        child: Stack(
          children: [
            // When the available space is taller than wide (desktop window
            // or an unlocked tablet), rotate the landscape table to fill
            // it. Pointer events are transformed by the rotation, so
            // dragging keeps working. The RotatedBox is always present
            // and only flips its quarterTurns, so the GameWidget stays
            // mounted across orientation changes — remounting it
            // mid-rotation used to leave the screen grey.
            Positioned.fill(
              child: OrientationBuilder(
                builder: (context, orientation) {
                  return RotatedBox(
                    quarterTurns: orientation == Orientation.portrait ? 1 : 0,
                    child: GameWidget(game: _game),
                  );
                },
              ),
            ),
            // Floating controls stay upright in screen space, even when
            // the table is rotated for portrait screens.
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
                  tooltip: 'New rack',
                  onPressed: _game.rack,
                ),
              ),
            ),
            // Win pop-up, centered; it hides itself after a few seconds
            // and never blocks the table.
            SafeArea(
              child: Center(
                child: IgnorePointer(
                  child: ValueListenableBuilder<int?>(
                    valueListenable: _game.winPlayer,
                    builder: (context, winner, _) => winner == null
                        ? const SizedBox.shrink()
                        : _Banner('Player $winner wins!'),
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
