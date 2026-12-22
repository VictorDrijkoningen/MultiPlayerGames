import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import '../../player_colors.dart';

/// Fish game palette: flat fills only, same design language as pool/golf.
abstract final class FishPalette {
  static const background = Color(0xFF17607D); // water
  static const sand = Color(0xFFD9C27A); // seabed
  static const coral = Color(0xFFE56AA2); // coral columns
  static const obstacle = Color(0xFFF2994A); // hostile fish
  static const body = Color(0xFFF5F5F0); // player fish bodies
  static const dark = Color(0xFF15151A); // eyes

  // Extra flat colors so corals come in random varieties.
  static const purple = Color(0xFF9B59D0);
  static const red = Color(0xFFD93A3A);
  static const yellow = Color(0xFFF2C94C);
  static const seaweed = Color(0xFF2E9E5B);
}

/// One player's fish: white body, player-colored hat.
///
/// The fish's race position is [worldX]; the camera follows the leader
/// (the fish with the highest worldX), so screen position shows how far
/// behind the leader a fish is. All fish swim forward at the same speed —
/// only mistakes (bumps) change relative positions.
class Fish extends Component {
  Fish({
    required this.player,
    required double worldX,
    required double y,
  }) : super(priority: 10) {
    this.worldX = worldX;
    start = Vector2(worldX, y);
    center = Vector2(worldX, y);
  }

  static const double startY = 360;

  final int player;

  /// Race position (world units). The camera tracks the leader's worldX.
  late double worldX;
  late final Vector2 start;
  Vector2 center = Vector2.zero();
  double vy = 0;

  /// Seconds left of the post-bump stumble: swimming pauses entirely.
  double stumble = 0;

  /// Extra backward velocity from the latest bump, decaying over time.
  double knock = 0;

  /// Seconds of immunity left after being bumped.
  double invuln = 0;

  /// Whether the fish is still in the race (on screen).
  bool alive = true;

  @override
  void render(Canvas canvas) {
    if (!alive) return;
    final r = FishGame.fishRadius;
    canvas.save();
    canvas.translate(center.x, center.y);
    canvas.rotate((vy / 900).clamp(-0.45, 0.6).toDouble());

    // Tail, behind the body.
    final tail = Path()
      ..moveTo(-r, 0)
      ..lineTo(-r - 14, -10)
      ..lineTo(-r - 14, 10)
      ..close();
    canvas.drawPath(tail, Paint()..color = FishPalette.body);

    // Body and the player-colored hat (dome on top).
    canvas.drawCircle(Offset.zero, r, Paint()..color = FishPalette.body);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(0, -r * 0.2), radius: r * 0.8),
      math.pi,
      math.pi,
      true,
      Paint()..color = PlayerColors.of(player),
    );

    // Eye.
    canvas.drawCircle(
      Offset(r * 0.45, -r * 0.25),
      3,
      Paint()..color = FishPalette.dark,
    );
    canvas.restore();
  }
}

/// A scrolling coral column pair that knocks fish back on contact. [x]
/// is the world-space position.
class CoralPair {
  CoralPair(
    this.x,
    this.gapCenter,
    this.gapHeight, {
    this.color = FishPalette.coral,
    List<CoralBranch>? topBranches,
    List<CoralBranch>? bottomBranches,
    List<double>? topKnobs,
    List<double>? bottomKnobs,
  })  : topBranches = topBranches ?? const [],
        bottomBranches = bottomBranches ?? const [],
        topKnobs = topKnobs ?? const [10, 10, 10],
        bottomKnobs = bottomKnobs ?? const [10, 10, 10];

  double x;
  final double gapCenter;
  final double gapHeight;
  final Color color;
  final List<CoralBranch> topBranches;
  final List<CoralBranch> bottomBranches;
  final List<double> topKnobs;
  final List<double> bottomKnobs;

  final Set<int> passedBy = {};

  Rect get top => Rect.fromLTWH(
        x,
        0,
        FishGame.coralWidth,
        gapCenter - gapHeight / 2,
      );

  Rect get bottom => Rect.fromLTWH(
        x,
        gapCenter + gapHeight / 2,
        FishGame.coralWidth,
        FishGame.floorTop - (gapCenter + gapHeight / 2),
      );
}

/// One side branch of a coral column: grows from a fraction [t] along the
/// trunk, pointing out to [side] (1 = right, -1 = left) and towards the
/// tip, reaching [lenFrac] of the trunk height.
class CoralBranch {
  CoralBranch({
    required this.t,
    required this.side,
    required this.lenFrac,
  });

  final double t;
  final int side;
  final double lenFrac;
}

/// A fish-shaped obstacle swimming towards the players. [worldX] is its
/// race position; it drifts left through the world on its own.
class ObstacleFish extends Component {
  ObstacleFish(this.worldX, this.y) : super(priority: 5) {
    center = Vector2(worldX, y);
  }

  static const double radius = 16;

  late double worldX;
  final double y;
  late Vector2 center;

  @override
  void render(Canvas canvas) {
    final r = radius;
    canvas.save();
    canvas.translate(center.x, center.y);

    // Tail on the right (the fish swims left).
    final tail = Path()
      ..moveTo(r, 0)
      ..lineTo(r + 12, -9)
      ..lineTo(r + 12, 9)
      ..close();
    canvas.drawPath(tail, Paint()..color = FishPalette.obstacle);

    canvas.drawCircle(Offset.zero, r, Paint()..color = FishPalette.obstacle);
    canvas.drawCircle(
      Offset(-r * 0.45, -r * 0.25),
      3,
      Paint()..color = FishPalette.dark,
    );
    canvas.restore();
  }
}

/// Flappy-style elimination race for 2-4 players on one shared
/// touchscreen.
///
/// All fish swim forward at the same speed, and the camera follows the
/// leader (rightmost fish), keeping it in the middle of the screen. A
/// bump makes a fish stumble: its swimming pauses while the rest of the
/// race pulls ahead — when the leader stumbles, the whole scene slows
/// down and the others catch up. Off the left edge of the screen means
/// out; the last fish still on screen wins the round.
class FishGame extends FlameGame with MultiTouchTapDetector {
  FishGame({required this.playerCount, int? seed}) : _random = math.Random(seed) {
    camera = CameraComponent.withFixedResolution(
      width: viewportWidth,
      height: viewportHeight,
      world: world,
    );
    camera.viewfinder.anchor = Anchor.topLeft;
  }

  final int playerCount;
  final math.Random _random;

  // --- world geometry (world units; fixed viewport is 1280x720) ---
  static const double viewportWidth = 1280;
  static const double viewportHeight = 720;
  static const double fishRadius = 18;
  static const double floorHeight = 70;
  static double get floorTop => viewportHeight - floorHeight;

  // --- race tuning ---
  /// Vertical flappy physics: gravity pull and the flap impulse.
  static const double gravity = 1500;
  static const double flapSpeed = -520;

  /// Forward swimming speed through the water (world px/s). All fish
  /// swim at this speed when clean.
  static const double swimSpeed = 150;

  /// After a bump a fish stumbles for this long: its swimming pauses, so
  /// the camera and everyone else pull ahead of it.
  static const double stumbleTime = 1.0;

  /// Fish trailing the leader by more than [catchUpStart] px get a small
  /// rubber-band boost so they are never fully stranded.
  static const double catchUpStart = 60;
  static const double catchUpFactor = 0.15;

  /// Environment speeds in world coordinates. While the camera tracks a
  /// clean leader, corals approach the screen at
  /// coralWorldSpeed + swimSpeed; when the leader stumbles, the camera
  /// slows and the whole scene slows down with it.
  static const double coralWorldSpeed = 70;
  static const double obstacleWorldSpeed = 150;

  /// Camera easing towards the leader.
  static const double _cameraPull = 8.0;
  static const double _cameraMaxSpeed = 260;

  /// Knockback impulse and immunity after bumping into something.
  static const double knockback = -260;
  static const double invulnTime = 0.8;

  /// Upward bounce when a fish hits the seabed.
  static const double floorBounce = -350;

  // --- obstacle spawning ---
  static const double coralWidth = 70;
  static const double gapHeight = 250;
  static const double coralSpacing = 430;

  final List<Fish> fishes = [];
  final List<CoralPair> corals = [];
  final List<ObstacleFish> obstacles = [];

  /// Camera position in world coordinates: the screen x of a world point
  /// is [screenXOf]. The camera eases towards the leader's worldX, so the
  /// leader always sits in the middle of the screen.
  double cameraX = 0;

  /// Obstacle pairs passed per player (1-based), for the screen to display.
  final ValueNotifier<Map<int, int>> score = ValueNotifier({});

  /// The player who won the round (last fish on screen), or null while a
  /// round is running / if everyone was pushed off at once.
  final ValueNotifier<int?> roundWinner = ValueNotifier(null);

  /// Whether the round has started (first flap).
  final ValueNotifier<bool> started = ValueNotifier(false);

  double _bobTime = 0;
  double _distanceSinceCoral = 0;
  double _obstacleTimer = 2.5;
  double _roundEndTimer = -1;

  /// Screen x of a world x.
  double screenXOf(double worldX) =>
      worldX - cameraX + viewportWidth / 2;

  /// Center x of [player]'s tap zone.
  double laneCenter(int player) => viewportWidth / playerCount * (player - 0.5);

  /// The player whose tap zone contains [worldPos].
  int playerForTap(Vector2 worldPos) {
    final lane = worldPos.x ~/ (viewportWidth / playerCount);
    return lane.clamp(0, playerCount - 1) + 1;
  }

  /// The rightmost swimming fish; null when nobody is left.
  Fish? findLeader() {
    Fish? leader;
    for (final f in fishes) {
      if (!f.alive) continue;
      if (leader == null || f.worldX > leader.worldX) leader = f;
    }
    return leader;
  }

  /// Swimming speed for [fish]: zero while stumbling, otherwise the base
  /// speed plus a small boost when trailing the [leader] far behind.
  double swimSpeedFor(Fish fish, Fish leader) {
    if (fish.stumble > 0) return 0;
    var speed = swimSpeed;
    if (leader.worldX - fish.worldX > catchUpStart) {
      speed *= 1 + catchUpFactor;
    }
    return speed;
  }

  @override
  Future<void> onLoad() async {
    world.add(_SceneOverlay(this)..priority = 0);
    newRound();
  }

  /// Resets everything: fresh fish in the middle, no obstacles, zero score.
  void newRound() {
    for (final f in fishes) {
      if (f.isMounted) f.removeFromParent();
    }
    fishes.clear();
    for (final o in obstacles) {
      if (o.isMounted) o.removeFromParent();
    }
    obstacles.clear();
    corals.clear();
    cameraX = 0;
    _distanceSinceCoral = 0;
    _obstacleTimer = 2.5;
    _roundEndTimer = -1;
    _bobTime = 0;
    roundWinner.value = null;
    started.value = false;
    score.value = {for (var p = 1; p <= playerCount; p++) p: 0};

    // All fish start together in the middle of the screen, slightly
    // staggered vertically so they don't perfectly overlap.
    for (var p = 1; p <= playerCount; p++) {
      final y = Fish.startY + (p - (playerCount + 1) / 2) * 50;
      final fish = Fish(player: p, worldX: 0, y: y);
      fishes.add(fish);
      world.add(fish);
    }
  }

  /// Flaps [player]'s fish (1-based). Starts the round on the first flap.
  void flap(int player) {
    final fish = fishes.where((f) => f.player == player).firstOrNull;
    if (fish == null || !fish.alive) return;
    started.value = true;
    fish.vy = flapSpeed;
  }

  @override
  void onTapUp(int pointerId, TapUpInfo info) {
    flap(playerForTap(camera.globalToLocal(info.eventPosition.widget)));
  }

  @override
  void update(double dt) {
    super.update(dt);
    final h = math.min(dt, 1 / 30);

    if (_roundEndTimer >= 0) {
      _roundEndTimer -= h;
      if (_roundEndTimer <= 0) newRound();
      return;
    }

    if (!started.value) {
      // Fish bob gently in place until the first flap.
      _bobTime += h;
      for (final f in fishes) {
        f.center = Vector2(
          screenXOf(f.start.x),
          f.start.y + 8 * math.sin(_bobTime * 3),
        );
      }
      return;
    }

    _stepCamera(h);
    _stepFish(h);
    _scrollWorld(h);
    _checkCollisions();
    _updateScore();
    _checkRoundEnd();
  }

  /// Eases the camera towards the leader. A stumbling leader stops
  /// advancing, so the camera — and the whole scene — slows down.
  void _stepCamera(double h) {
    final leader = findLeader();
    if (leader == null) return;
    final vel = ((leader.worldX - cameraX) * _cameraPull)
        .clamp(-_cameraMaxSpeed, _cameraMaxSpeed)
        .toDouble();
    cameraX += vel * h;
    _distanceSinceCoral += math.max(0.0, vel * h);
  }

  void _stepFish(double h) {
    final leader = findLeader();
    if (leader == null) return;

    for (final f in fishes) {
      if (!f.alive) continue;

      // Vertical: gravity, ceiling bump, seabed bounce.
      f.vy = math.min(f.vy + gravity * h, 900);
      var y = f.center.y + f.vy * h;
      if (y < fishRadius) {
        y = fishRadius;
        f.vy = 0;
      }
      if (y >= floorTop - fishRadius) {
        y = floorTop - fishRadius;
        if (f.vy > 0) {
          f.vy = floorBounce;
          _bump(f);
        }
      }

      // Horizontal: forward swimming (paused while stumbling) plus
      // decaying knockback. Nobody has a recovery privilege — a mistake
      // costs the same ground no matter who made it.
      if (f.stumble > 0) f.stumble = math.max(0, f.stumble - h);
      f.knock *= math.exp(-3 * h);
      f.worldX += (swimSpeedFor(f, leader) + f.knock) * h;
      if (f.invuln > 0) f.invuln = math.max(0, f.invuln - h);
      f.center = Vector2(screenXOf(f.worldX), y);

      // Pushed off the left edge of the screen: out of the round.
      if (cameraX - f.worldX > viewportWidth / 2 + fishRadius) {
        f.alive = false;
      }
    }
  }

  /// Knocks [fish] back and grants brief immunity so a single bump can't
  /// hit twice in a row.
  void _bump(Fish fish) {
    if (fish.invuln > 0) return;
    fish.knock = knockback;
    fish.invuln = invulnTime;
    fish.stumble = stumbleTime;
  }

  void _scrollWorld(double h) {
    for (final c in corals) {
      c.x -= coralWorldSpeed * h;
    }
    if (_distanceSinceCoral >= coralSpacing) {
      _distanceSinceCoral = 0;
      _spawnCorals();
    }

    for (final o in obstacles) {
      o.worldX -= obstacleWorldSpeed * h;
    }
    _obstacleTimer -= h;
    if (_obstacleTimer <= 0) {
      _obstacleTimer = 1.2 + _random.nextDouble() * 1.2;
      _spawnObstacleFish();
    }

    // Cull everything that left the screen behind the camera.
    corals.removeWhere((c) => c.x < cameraX - 730);
    final gone =
        obstacles.where((o) => o.worldX < cameraX - 680).toList();
    for (final o in gone) {
      o.removeFromParent();
      obstacles.remove(o);
    }
    for (final o in obstacles) {
      o.center = Vector2(screenXOf(o.worldX), o.y);
    }
  }

  void _spawnCorals() {
    final minCenter = gapHeight / 2 + 60;
    final maxCenter = floorTop - gapHeight / 2 - 60;
    final gapCenter =
        minCenter + _random.nextDouble() * (maxCenter - minCenter);
    final (topBranches, topKnobs) = _randomCoralDecor();
    final (bottomBranches, bottomKnobs) = _randomCoralDecor();
    corals.add(CoralPair(
      cameraX + viewportWidth / 2 + 40,
      gapCenter,
      gapHeight,
      color: coralColors[_random.nextInt(coralColors.length)],
      topBranches: topBranches,
      bottomBranches: bottomBranches,
      topKnobs: topKnobs,
      bottomKnobs: bottomKnobs,
    ));
  }

  /// Flat colors corals are drawn in (hostile-fish orange is left out so
  /// obstacles stay distinguishable).
  static const List<Color> coralColors = [
    FishPalette.coral, // pink
    FishPalette.purple,
    FishPalette.red,
    FishPalette.yellow,
    FishPalette.seaweed,
  ];

  /// Random branch stubs and tip knob radii for one coral column.
  (List<CoralBranch>, List<double>) _randomCoralDecor() {
    final branches = <CoralBranch>[
      for (var i = 0, n = 2 + _random.nextInt(3); i < n; i++)
        CoralBranch(
          t: 0.15 + _random.nextDouble() * 0.7,
          side: _random.nextBool() ? 1 : -1,
          lenFrac: 0.12 + _random.nextDouble() * 0.18,
        ),
    ];
    final knobs = [
      for (var i = 0; i < 3; i++) 6.0 + _random.nextDouble() * 7.0,
    ];
    return (branches, knobs);
  }

  void _spawnObstacleFish() {
    final y = 80 + _random.nextDouble() * (floorTop - 140);
    obstacles.add(ObstacleFish(cameraX + viewportWidth / 2 + 30, y));
    world.add(obstacles.last);
  }

  void _checkCollisions() {
    for (final f in fishes.where((f) => f.alive)) {
      if (f.invuln > 0) continue;
      for (final c in corals) {
        final near = fishRadius.toDouble();
        final pos = Offset(f.worldX, f.center.y);
        if (c.top.inflate(near).contains(pos) ||
            c.bottom.inflate(near).contains(pos)) {
          _bump(f);
          break;
        }
      }
      if (f.invuln > 0) continue;
      for (final o in obstacles) {
        final dx = o.worldX - f.worldX;
        final dy = o.y - f.center.y;
        if (math.sqrt(dx * dx + dy * dy) <
            ObstacleFish.radius + fishRadius) {
          _bump(f);
          break;
        }
      }
    }

    // Fish-fish collisions: separate the pair and bump both.
    final swimmers = fishes.where((f) => f.alive).toList();
    for (var i = 0; i < swimmers.length; i++) {
      for (var j = i + 1; j < swimmers.length; j++) {
        final a = swimmers[i];
        final b = swimmers[j];
        final dx = b.worldX - a.worldX;
        final dy = b.center.y - a.center.y;
        final dist = math.sqrt(dx * dx + dy * dy);
        const minDist = fishRadius * 2;
        if (dist >= minDist || dist == 0) continue;

        final nx = dx / dist;
        final ny = dy / dist;
        final overlap = minDist - dist;
        a.worldX -= nx * overlap / 2;
        b.worldX += nx * overlap / 2;
        a.center = Vector2(a.center.x, a.center.y - ny * overlap / 2);
        b.center = Vector2(b.center.x, b.center.y + ny * overlap / 2);
        _bump(a);
        _bump(b);
      }
    }
  }

  void _updateScore() {
    var changed = false;
    final current = Map<int, int>.of(score.value);
    for (final f in fishes.where((f) => f.alive)) {
      for (final c in corals) {
        if (c.x + coralWidth < f.worldX && c.passedBy.add(f.player)) {
          current[f.player] = (current[f.player] ?? 0) + 1;
          changed = true;
        }
      }
    }
    if (changed) score.value = current;
  }

  void _checkRoundEnd() {
    if (_roundEndTimer >= 0) return;
    final alive = fishes.where((f) => f.alive).toList();
    if (alive.length > 1) return;
    roundWinner.value = alive.isEmpty ? null : alive.single.player;
    _roundEndTimer = 2.0; // brief pause to see the outcome
  }
}

/// Draws the static scene (seabed, lane markers) plus the corals, in
/// screen space. All flat fills.
class _SceneOverlay extends Component {
  _SceneOverlay(this.game);

  final FishGame game;

  @override
  void render(Canvas canvas) {
    // Seabed.
    canvas.drawRect(
      Rect.fromLTWH(
        0,
        FishGame.floorTop,
        FishGame.viewportWidth,
        FishGame.floorHeight,
      ),
      Paint()..color = FishPalette.sand,
    );

    // One tap-zone marker per player, on the seabed.
    for (var p = 1; p <= game.playerCount; p++) {
      canvas.drawCircle(
        Offset(
            game.laneCenter(p), FishGame.floorTop + FishGame.floorHeight / 2),
        12,
        Paint()..color = PlayerColors.of(p),
      );
    }

    // Coral columns, converted to screen space.
    final dx = FishGame.viewportWidth / 2 - game.cameraX;
    for (final c in game.corals) {
      _drawCoralColumn(
        canvas,
        c.top.shift(Offset(dx, 0)),
        color: c.color,
        branches: c.topBranches,
        knobs: c.topKnobs,
        growsDown: true,
      );
      _drawCoralColumn(
        canvas,
        c.bottom.shift(Offset(dx, 0)),
        color: c.color,
        branches: c.bottomBranches,
        knobs: c.bottomKnobs,
        growsDown: false,
      );
    }
  }

  /// One coral column: trunk with side branches (thick rounded strokes
  /// reaching towards the tip) and knobs along the tip edge. Flat fills.
  void _drawCoralColumn(
    Canvas canvas,
    Rect trunk, {
    required Color color,
    required List<CoralBranch> branches,
    required List<double> knobs,
    required bool growsDown,
  }) {
    final paint = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(trunk, const Radius.circular(10)),
      paint,
    );

    final branchPaint = Paint()
      ..color = color
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    for (final b in branches) {
      final baseY = growsDown
          ? trunk.top + b.t * trunk.height
          : trunk.bottom - b.t * trunk.height;
      final reach = b.lenFrac * trunk.height;
      canvas.drawLine(
        Offset(trunk.center.dx, baseY),
        Offset(
          trunk.center.dx + b.side * reach * 0.7,
          baseY + (growsDown ? 1 : -1) * reach * 0.7,
        ),
        branchPaint,
      );
    }

    final knobPaint = Paint()..color = color;
    final tipY = growsDown ? trunk.bottom : trunk.top;
    canvas.drawCircle(
      Offset(trunk.center.dx - trunk.width / 3, tipY),
      knobs[0],
      knobPaint,
    );
    canvas.drawCircle(
      Offset(trunk.center.dx, tipY + (growsDown ? 4 : -4)),
      knobs[1],
      knobPaint,
    );
    canvas.drawCircle(
      Offset(trunk.center.dx + trunk.width / 3, tipY),
      knobs[2],
      knobPaint,
    );
  }
}
