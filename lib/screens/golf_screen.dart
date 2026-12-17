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
      appBar: AppBar(
        title: Text('Golf · ${widget.playerCount} player${widget.playerCount == 1 ? '' : 's'}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.replay_outlined),
            tooltip: 'New course',
            onPressed: _game.newCourse,
          ),
        ],
      ),
      body: ColoredBox(
        color: GolfPalette.background,
        child: Column(
          children: [
            _StrokeBar(game: _game),
            Expanded(child: GameWidget(game: _game)),
          ],
        ),
      ),
    );
  }
}

/// Live stroke counts, one colored dot per player.
class _StrokeBar extends StatelessWidget {
  const _StrokeBar({required this.game});

  final GolfGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<int, int>>(
      valueListenable: game.strokes,
      builder: (context, strokes, _) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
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
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
