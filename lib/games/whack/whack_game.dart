import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import '../../player_colors.dart';

/// Whack-a-mole palette: flat fills only, same design language as the
/// other games.
abstract final class WhackPalette {
  static const background = Color(0xFF101820); // page behind the field
  static const ground = Color(0xFF58A15C); // grass
  static const hole = Color(0xFF15151A); // mole holes
  static const mole = Color(0xFF8A5A3B); // mole bodies
  static const dark = Color(0xFF15151A); // eyes and nose
}

/// A mole popping out of a grid hole. The headband shows which player the
/// mole belongs to: pressing it scores a point for that player.
class Mole extends Component {
  Mole({
    required this.player,
    required this.slot,
    required this.timeLeft,
    required this.center,
  }) : super(priority: 10);

  static const double radius = 46;

  /// 1-based player number; the headband color follows [PlayerColors].
  final int player;

  /// Grid slot (row-major, 0 = top-left) this mole popped out of.
  final int slot;

  /// Seconds left before the mole ducks back into its hole.
  double timeLeft;

  late Vector2 center;

  /// Square body bounds; the press hit area matches the visuals.
  Rect get bounds => Rect.fromCenter(
        center: center.toOffset(),
        width: radius * 1.8,
        height: radius * 1.8,
      );

  bool hitTest(Vector2 p) => bounds.contains(p.toOffset());

  @override
  void render(Canvas canvas) {
    final body = bounds;

    // Square body with a flat bottom.
    canvas.drawRect(body, Paint()..color = WhackPalette.mole);

    // Square headband: a straight player-colored band across the head.
    canvas.drawRect(
      Rect.fromLTWH(body.left, body.top + body.height * 0.18, body.width, 16),
      Paint()..color = PlayerColors.of(player),
    );

    // Eyes and nose.
    final dark = Paint()..color = WhackPalette.dark;
    canvas.drawCircle(
        Offset(body.left + body.width * 0.3, body.top + body.height * 0.5),
        5,
        dark);
    canvas.drawCircle(
        Offset(body.left + body.width * 0.7, body.top + body.height * 0.5),
        5,
        dark);
    canvas.drawCircle(
        Offset(body.center.dx, body.top + body.height * 0.75), 7, dark);
  }
}

/// Whack-a-mole for 2-4 players on one shared touchscreen.
///
/// Moles pop up in a 3x4 grid of holes and duck back down if they are not
/// pressed in time. Each mole wears a headband in a player's color;
/// pressing a mole gives 1 point to the player whose color it shows.
/// Moles are dealt to players in shuffled rounds, so everyone gets the
/// same number of spawn chances. Rounds last [roundDuration] seconds;
/// the highest score wins.
class WhackGame extends FlameGame with MultiTouchTapDetector {
  WhackGame({required this.playerCount, int? seed})
      : _random = math.Random(seed) {
    camera = CameraComponent.withFixedResolution(
      width: viewportWidth,
      height: viewportHeight,
      world: world,
    );
    camera.viewfinder.anchor = Anchor.topLeft;
  }

  final int playerCount;
  final math.Random _random;

  // --- field geometry (world units; fixed viewport is 1280x720) ---
  static const double viewportWidth = 1280;
  static const double viewportHeight = 720;
  static const int gridColumns = 4;
  static const int gridRows = 3;
  static const int slotCount = gridColumns * gridRows;
  static const double cellWidth = 250;
  static const double cellHeight = 190;

  // --- tuning ---
  static const double spawnInterval = 0.8; // seconds between moles
  static const double moleUpTime = 1.8; // seconds before a mole ducks
  static const double roundDuration = 20; // seconds per round

  final List<Mole> moles = [];

  /// Grid slots currently occupied by a mole.
  final Set<int> _occupiedSlots = {};

  /// Points per player (1-based), for the screen to display.
  final ValueNotifier<Map<int, int>> score = ValueNotifier({});

  /// Whole seconds left in the current round, for the screen to display.
  final ValueNotifier<int> secondsLeft = ValueNotifier(roundDuration.toInt());

  /// The player with the highest score when the round ended, or null for
  /// a draw (or while the round is running).
  final ValueNotifier<int?> roundWinner = ValueNotifier(null);

  /// Whether the round has ended and the result is being shown.
  final ValueNotifier<bool> roundOver = ValueNotifier(false);

  double _timeLeft = roundDuration;
  double _roundEndTimer = -1;
  double _spawnTimer = 0;

  /// Shuffled player order for the current spawn cycle; refilled whenever
  /// it runs out. Cycling through it keeps spawn counts balanced: at any
  /// moment every player has had the same number of mole spawns, give or
  /// take one.
  final List<int> _spawnOrder = [];
  int _spawnOrderIndex = 0;

  @override
  Color backgroundColor() => WhackPalette.background;

  @override
  Future<void> onLoad() async {
    world.add(_GroundOverlay(this)..priority = 0);
    reset();
  }

  /// Center of [slot] in world coordinates (row-major, 0 = top-left).
  Vector2 slotCenter(int slot) {
    final col = slot % gridColumns;
    final row = slot ~/ gridColumns;
    final startX = (viewportWidth - cellWidth * gridColumns) / 2;
    final startY = (viewportHeight - cellHeight * gridRows) / 2;
    return Vector2(
      startX + col * cellWidth + cellWidth / 2,
      startY + row * cellHeight + cellHeight / 2,
    );
  }

  /// Clears the field and restarts the round and the score.
  void reset() {
    for (final mole in moles) {
      if (mole.isMounted) mole.removeFromParent();
    }
    moles.clear();
    _occupiedSlots.clear();
    _spawnTimer = 0;
    _spawnOrder.clear();
    _spawnOrderIndex = 0;
    _timeLeft = roundDuration;
    _roundEndTimer = -1;
    secondsLeft.value = roundDuration.toInt();
    roundWinner.value = null;
    roundOver.value = false;
    score.value = {for (var p = 1; p <= playerCount; p++) p: 0};
  }

  @override
  void update(double dt) {
    super.update(dt);
    final h = math.min(dt, 1 / 30);

    if (roundOver.value) {
      _roundEndTimer -= h;
      if (_roundEndTimer <= 0) reset();
      return;
    }

    _timeLeft -= h;
    final secs = _timeLeft.ceil().clamp(0, roundDuration.toInt());
    if (secs != secondsLeft.value) secondsLeft.value = secs;
    if (_timeLeft <= 0) {
      _endRound();
      return;
    }

    _spawnTimer -= h;
    if (_spawnTimer <= 0) {
      _spawnTimer = spawnInterval;
      _spawnMole();
    }

    for (final mole in moles.toList()) {
      mole.timeLeft -= h;
      if (mole.timeLeft <= 0) _removeMole(mole);
    }
  }

  /// Ends the round: clears the field and picks the highest scorer, or a
  /// draw when several players tie (including everyone on zero).
  void _endRound() {
    for (final mole in moles.toList()) {
      _removeMole(mole);
    }
    var best = -1;
    final leaders = <int>[];
    score.value.forEach((player, points) {
      if (points > best) {
        best = points;
        leaders
          ..clear()
          ..add(player);
      } else if (points == best) {
        leaders.add(player);
      }
    });
    roundWinner.value = leaders.length == 1 ? leaders.single : null;
    roundOver.value = true;
    _roundEndTimer = 2.0; // brief pause to see the outcome
  }

  /// The player owning the next mole. Draws from shuffled cycles of all
  /// players, so no one gets more spawn chances than anyone else.
  int _nextMolePlayer() {
    if (_spawnOrderIndex >= _spawnOrder.length) {
      _spawnOrder
        ..clear()
        ..addAll(List.generate(playerCount, (i) => i + 1)..shuffle(_random));
      _spawnOrderIndex = 0;
    }
    return _spawnOrder[_spawnOrderIndex++];
  }

  void _spawnMole() {
    final freeSlots = [
      for (var s = 0; s < slotCount; s++)
        if (!_occupiedSlots.contains(s)) s,
    ];
    if (freeSlots.isEmpty) return;
    final slot = freeSlots[_random.nextInt(freeSlots.length)];
    final mole = Mole(
      player: _nextMolePlayer(),
      slot: slot,
      timeLeft: moleUpTime,
      center: slotCenter(slot),
    );
    moles.add(mole);
    _occupiedSlots.add(slot);
    world.add(mole);
  }

  void _removeMole(Mole mole) {
    moles.remove(mole);
    _occupiedSlots.remove(mole.slot);
    if (mole.isMounted) mole.removeFromParent();
  }

  /// Presses the mole at [worldPos], if any, scoring its owner. Public so
  /// tests can drive it directly.
  void pressAt(Vector2 worldPos) {
    for (final mole in moles) {
      if (mole.hitTest(worldPos)) {
        final current = Map<int, int>.of(score.value);
        current[mole.player] = (current[mole.player] ?? 0) + 1;
        score.value = current;
        _removeMole(mole);
        return;
      }
    }
  }

  @override
  void onTapUp(int pointerId, TapUpInfo info) {
    pressAt(camera.globalToLocal(info.eventPosition.widget));
  }
}

/// Draws the field: flat grass and a dark hole at every grid slot, in
/// screen space.
class _GroundOverlay extends Component {
  _GroundOverlay(this.game);

  final WhackGame game;

  @override
  void render(Canvas canvas) {
    canvas.drawRect(
      Rect.fromLTWH(
        0,
        0,
        WhackGame.viewportWidth,
        WhackGame.viewportHeight,
      ),
      Paint()..color = WhackPalette.ground,
    );

    final holePaint = Paint()..color = WhackPalette.hole;
    for (var s = 0; s < WhackGame.slotCount; s++) {
      final c = game.slotCenter(s);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(c.x, c.y + Mole.radius * 0.55),
          width: 150,
          height: 56,
        ),
        holePaint,
      );
    }
  }
}
