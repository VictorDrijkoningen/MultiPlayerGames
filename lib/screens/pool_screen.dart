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
      appBar: AppBar(
        title: Text('Pool · ${widget.playerCount} player${widget.playerCount == 1 ? '' : 's'}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.replay_outlined),
            tooltip: 'New rack',
            onPressed: _game.rack,
          ),
        ],
      ),
      body: ColoredBox(
        color: PoolPalette.background,
        child: GameWidget(game: _game),
      ),
    );
  }
}
