import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import '../../player_colors.dart';

/// The complete color palette of the pool table. Deliberately small and flat:
/// no gradients, no shading — every surface is a single solid fill.
/// Player ball colors come from [PlayerColors], shared across all games.
abstract final class PoolPalette {
  static const background = Color(0xFF101820); // page behind the table
  static const felt = Color(0xFF2E9E5B); // cloth
  static const rail = Color(0xFF7A4E2D); // wooden cushions
  static const pocket = Color(0xFF15151A); // holes
  static const marker = Color(0xFFF5F5F0); // diamonds, lines, spots
  static const cue = Color(0xFFF5F5F0); // cue ball
  static const eight = Color(0xFF26262B); // black
}

enum BallType { cue, red, yellow, blue, purple, eight }

extension BallTypeColor on BallType {
  Color get color => switch (this) {
        BallType.cue => PoolPalette.cue,
        BallType.red => PlayerColors.red,
        BallType.yellow => PlayerColors.yellow,
        BallType.blue => PlayerColors.blue,
        BallType.purple => PlayerColors.purple,
        BallType.eight => PoolPalette.eight,
      };
}

/// A single ball: solid color disc with position/velocity in world units.
class Ball extends CircleComponent {
  Ball({
    required this.type,
    required Vector2 center,
    required double radius,
  }) : super(radius: radius, paint: Paint()..color = type.color) {
    this.center = center;
  }

  final BallType type;
  Vector2 velocity = Vector2.zero();
  bool potted = false;
  // `center` (the middle of the circle) is inherited from PositionComponent.
}

/// Draws the table: rails, felt, pockets, diamonds and markings.
/// Everything is flat fills; the only "detail" is geometry.
class TableComponent extends PositionComponent {
  TableComponent({required this.feltRect, required this.pockets});

  final Rect feltRect;
  final List<Vector2> pockets;

  @override
  void render(Canvas canvas) {
    // Outer wooden frame.
    final outer = RRect.fromRectAndRadius(
      feltRect.inflate(_railThickness),
      const Radius.circular(14),
    );
    canvas.drawRRect(outer, Paint()..color = PoolPalette.rail);

    // Cloth.
    canvas.drawRect(feltRect, Paint()..color = PoolPalette.felt);

    // Pockets.
    final pocketPaint = Paint()..color = PoolPalette.pocket;
    for (final p in pockets) {
      canvas.drawCircle(p.toOffset(), PoolGame.pocketRadius, pocketPaint);
    }

    // Diamond sights on the rails (skip the middle of the long rails,
    // where the middle pockets sit).
    final markerPaint = Paint()..color = PoolPalette.marker;
    const r = 4.0;
    for (var i = 1; i <= 7; i++) {
      if (i == 4) continue; // middle pocket
      final x = feltRect.left + feltRect.width * i / 8;
      canvas.drawCircle(Offset(x, feltRect.top - _railThickness / 2), r, markerPaint);
      canvas.drawCircle(Offset(x, feltRect.bottom + _railThickness / 2), r, markerPaint);
    }
    for (var i = 1; i <= 3; i++) {
      final y = feltRect.top + feltRect.height * i / 4;
      canvas.drawCircle(Offset(feltRect.left - _railThickness / 2, y), r, markerPaint);
      canvas.drawCircle(Offset(feltRect.right + _railThickness / 2, y), r, markerPaint);
    }

    // Head string line and foot spot.
    final linePaint = Paint()
      ..color = PoolPalette.marker.withValues(alpha: 0.25)
      ..strokeWidth = 2;
    canvas.drawLine(
      Offset(PoolGame.headSpot.x, feltRect.top),
      Offset(PoolGame.headSpot.x, feltRect.bottom),
      linePaint,
    );
    final spotPaint = Paint()..color = PoolPalette.marker.withValues(alpha: 0.5);
    canvas.drawCircle(PoolGame.footSpot.toOffset(), 4, spotPaint);
  }

  static const double _railThickness = PoolGame.railThickness;
}

/// Fills the whole viewport with the current player's color, behind the
/// table. Repaints itself every frame so turn changes are visible.
class _TurnBackground extends RectangleComponent {
  _TurnBackground(this.game)
      : super(
          position: Vector2.zero(),
          size: Vector2(PoolGame.viewportWidth, PoolGame.viewportHeight),
          priority: -100,
        );

  final PoolGame game;

  @override
  void update(double dt) {
    super.update(dt);
    paint.color = PlayerColors.of(game.turnPlayer.value);
  }
}

/// Renders aiming feedback: the pull-back line and the projected shot line.
class AimOverlay extends Component {
  AimOverlay(this.game);

  final PoolGame game;

  @override
  void render(Canvas canvas) {
    final cue = game.cueBall;
    if (cue == null) return;

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = PoolPalette.marker.withValues(alpha: 0.35);
    if (game.canShoot) {
      // Show the cue ball is grabbable.
      canvas.drawCircle(cue.center.toOffset(), PoolGame.ballRadius + 5, ringPaint);
    }

    if (!game.aiming || game.dragStart == null || game.dragCurrent == null) {
      return;
    }

    final drag = game.dragCurrent! - game.dragStart!;
    if (drag.length < 2) return;

    // Pull-back stub behind the cue ball, length proportional to power.
    final pullLength = drag.length.clamp(0.0, PoolGame.maxDrag);
    final clampedPull = drag.normalized() * pullLength;
    final pullPaint = Paint()
      ..strokeWidth = 3
      ..color = PoolPalette.marker.withValues(alpha: 0.3);
    canvas.drawLine(
      cue.center.toOffset(),
      (cue.center + clampedPull).toOffset(),
      pullPaint,
    );

    // Projected shot line, in the opposite direction of the drag.
    final power = clampedPull.length / PoolGame.maxDrag;
    final shotDir = -clampedPull.normalized();
    final shotLine = shotDir * (70 + 260 * power);
    final shotPaint = Paint()
      ..strokeWidth = 3
      ..color = PoolPalette.marker.withValues(alpha: 0.8);
    canvas.drawLine(
      cue.center.toOffset(),
      (cue.center + shotLine).toOffset(),
      shotPaint,
    );
  }
}

class PoolGame extends FlameGame with MultiTouchDragDetector {
  PoolGame({required this.playerCount}) {
    camera = CameraComponent.withFixedResolution(
      width: 1280,
      height: 720,
      world: world,
    );
    camera.viewfinder.anchor = Anchor.topLeft;
  }

  @override
  Color backgroundColor() => PoolPalette.background;

  final int playerCount;

  // --- table geometry (world units; the fixed viewport is 1280x720) ---
  static const double viewportWidth = 1280;
  static const double viewportHeight = 720;
  static const double railThickness = 40;
  static const double ballRadius = 14;
  static const double pocketRadius = 30;
  static final Rect feltRect = Rect.fromLTWH(130, 110, 1020, 500);
  static final Vector2 headSpot = Vector2(feltRect.left + feltRect.width * 0.25, 360);
  static final Vector2 footSpot = Vector2(feltRect.left + feltRect.width * 0.75, 360);

  static final List<Vector2> pockets = [
    feltRect.topLeft.toVector2(),
    feltRect.topRight.toVector2(),
    feltRect.bottomLeft.toVector2(),
    feltRect.bottomRight.toVector2(),
    Vector2(feltRect.center.dx, feltRect.top),
    Vector2(feltRect.center.dx, feltRect.bottom),
  ];

  // --- physics tuning ---
  static const double _friction = 0.55; // exponential velocity decay per second
  static const double _stopSpeed = 6;
  static const double _cushionRestitution = 0.82;
  static const double _ballRestitution = 0.95;
  static const int _substeps = 4;

  // --- shooting tuning ---
  static const double maxDrag = 280;
  static const double minDrag = 12;
  static const double maxPower = 1400;

  final List<Ball> balls = [];
  Ball? cueBall;

  /// The player whose turn it is (1-based). The Flutter overlay listens to
  /// this to show the current player's color indicator.
  final ValueNotifier<int> turnPlayer = ValueNotifier(1);
  bool _shotActive = false;
  bool _cueBallPotted = false;
  int _pottedThisShot = 0;

  bool aiming = false;
  Vector2? dragStart;
  Vector2? dragCurrent;

  /// The player who won, shown in a pop-up for a few seconds. The table
  /// is NOT reset afterwards; play can continue once the pop-up hides.
  final ValueNotifier<int?> winPlayer = ValueNotifier(null);
  static const double _winPopupTime = 3.0;
  double _winTimer = -1;
  bool _hasWinner = false;

  /// Pot counter and the moment each player cleared their color, used to
  /// pick a winner when several players are cleared at once.
  int _potCounter = 0;
  final Map<int, int> _clearedAt = {};

  bool get canShoot =>
      !aiming &&
      _winTimer < 0 && // no shooting while the win pop-up is showing
      balls.every((b) => b.potted || b.velocity.length2 < _stopSpeed * _stopSpeed);

  bool get _allObjectBallsPotted =>
      !balls.any((b) => b.type != BallType.cue && !b.potted);

  @override
  Future<void> onLoad() async {
    // The area around the table shows the current player's color. A real
    // component is needed here because backgroundColor() is latched by
    // Flame instead of being re-queried every frame.
    world.add(_TurnBackground(this));
    world.add(TableComponent(feltRect: feltRect, pockets: pockets));
    world.add(AimOverlay(this)..priority = 100);
    rack();
  }

  /// Removes all balls and lays a fresh rack for [playerCount] players.
  ///
  /// Each player gets one ball color, in equal amounts:
  ///  - 1-2 players: 7 red + 7 yellow + the black 8-ball (15 balls)
  ///  - 3 players:   5 red + 5 yellow + 5 blue (15 balls; 14 colored balls
  ///    would not split evenly three ways, so the 8-ball is left out)
  ///  - 4 players:   4 of each color + the 8-ball (17 balls, two extras)
  void rack() {
    for (final ball in balls) {
      if (ball.isMounted) ball.removeFromParent();
    }
    balls.clear();
    _cueBallPotted = false;
    turnPlayer.value = 1;
    _shotActive = false;
    _potCounter = 0;
    _clearedAt.clear();
    _hasWinner = false;
    _winTimer = -1;
    winPlayer.value = null;

    cueBall = _spawn(BallType.cue, headSpot);

    final colorCount = playerCount <= 2 ? 2 : playerCount;
    final colors = switch (colorCount) {
      2 => [BallType.red, BallType.yellow],
      3 => [BallType.red, BallType.yellow, BallType.blue],
      _ => [
          BallType.red,
          BallType.yellow,
          BallType.blue,
          BallType.purple,
        ],
    };
    final perColor = switch (colorCount) {
      2 => 7,
      3 => 5,
      _ => 4,
    };

    // Round-robin so neighboring balls in the rack have different colors.
    final order = <BallType>[
      for (var i = 0; i < perColor; i++) ...colors,
    ];
    if (colorCount != 3) order.insert(4, BallType.eight); // 3rd row centre

    // Triangle rows growing from the foot spot; the last row is centered
    // if the ball count is not a triangular number (4 players: 17 balls).
    const gap = ballRadius * 2 + 0.5;
    final rowDx = math.sqrt(3) / 2 * gap;
    var i = 0;
    var row = 0;
    while (i < order.length) {
      final rowSize = math.min(row + 1, order.length - i);
      for (var k = 0; k < rowSize; k++) {
        final center = Vector2(
          footSpot.x + row * rowDx,
          footSpot.y + (k - (rowSize - 1) / 2) * gap,
        );
        _spawn(order[i++], center);
      }
      row++;
    }
  }

  Ball _spawn(BallType type, Vector2 center) {
    final ball = Ball(type: type, center: center, radius: ballRadius);
    balls.add(ball);
    world.add(ball);
    return ball;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_winTimer >= 0) {
      _winTimer -= dt;
      if (_winTimer <= 0) {
        _winTimer = -1;
        // The pop-up hides, but the table stays exactly as it is: anyone
        // can keep playing (or use the replay button for a fresh rack).
        winPlayer.value = null;
      }
    }

    final h = math.min(dt, 1 / 30) / _substeps;
    for (var s = 0; s < _substeps; s++) {
      _step(h);
    }

    // Turn tracking: once a shot has set the balls moving, the turn passes
    // to the next player when everything has come to rest again — unless
    // the shooter sank one of their own balls, in which case they shoot
    // again. [shoot] marks the shot active immediately, so even a shot
    // that starts and ends within a single frame resolves correctly.
    final anyMoving = balls.any((b) => !b.potted && !b.velocity.isZero());
    if (anyMoving) {
      if (!_shotActive) _pottedThisShot = 0; // a new shot is starting
      _shotActive = true;
    } else if (_shotActive) {
      _shotActive = false;
      if (_pottedThisShot == 0) {
        turnPlayer.value = turnPlayer.value % playerCount + 1;
      }
    }

    // Respot the cue ball only once the table has come to rest again.
    if (_cueBallPotted && !anyMoving) {
      _cueBallPotted = false;
      _respotCue(cueBall!);
    }
  }

  void _step(double h) {
    for (final ball in balls) {
      if (ball.potted || ball.velocity.isZero()) continue;

      ball.center += ball.velocity * h;
      _bounceOffCushions(ball);
      _checkPockets(ball);

      ball.velocity *= math.exp(-_friction * h);
      if (ball.velocity.length < _stopSpeed) {
        ball.velocity = Vector2.zero();
      }
    }
    _resolveBallCollisions();
  }

  void _bounceOffCushions(Ball ball) {
    final r = ballRadius;
    final min = feltRect.topLeft.toVector2() + Vector2.all(r);
    final max = feltRect.bottomRight.toVector2() - Vector2.all(r);

    if (ball.center.x < min.x) {
      ball.center.x = min.x;
      if (ball.velocity.x < 0) ball.velocity.x = -ball.velocity.x * _cushionRestitution;
    } else if (ball.center.x > max.x) {
      ball.center.x = max.x;
      if (ball.velocity.x > 0) ball.velocity.x = -ball.velocity.x * _cushionRestitution;
    }
    if (ball.center.y < min.y) {
      ball.center.y = min.y;
      if (ball.velocity.y < 0) ball.velocity.y = -ball.velocity.y * _cushionRestitution;
    } else if (ball.center.y > max.y) {
      ball.center.y = max.y;
      if (ball.velocity.y > 0) ball.velocity.y = -ball.velocity.y * _cushionRestitution;
    }
  }

  void _checkPockets(Ball ball) {
    for (final pocket in pockets) {
      if ((ball.center - pocket).length < pocketRadius) {
        _pot(ball);
        return;
      }
    }
  }

  void _pot(Ball ball) {
    ball.velocity = Vector2.zero();
    if (ball.type == BallType.cue) {
      // Take the cue ball off the table; it comes back once everything
      // has stopped (see update).
      ball.potted = true;
      ball.removeFromParent();
      _cueBallPotted = true;
    } else {
      ball.potted = true;
      ball.removeFromParent();
      _potCounter++;
      // Only sinking your own colour earns another shot; potting another
      // player's ball (or the neutral 8-ball) lets the turn pass. In solo
      // play every ball is the player's own.
      if (playerCount == 1 || _ballOwner(ball.type) == turnPlayer.value) {
        _pottedThisShot++;
      }
      _updateCleared();
      _checkWin();
    }
  }

  /// Whether the rack includes the black 8-ball (all player counts except
  /// 3). The ball stays in [balls] after being potted, so this works for
  /// the whole game.
  bool get _hasEightBall => balls.any((b) => b.type == BallType.eight);

  bool get _eightBallPotted =>
      balls.any((b) => b.type == BallType.eight && b.potted);

  /// Whether [player] has every ball of their color potted. In solo play
  /// the single player owns every color.
  bool _colorCleared(int player) {
    if (playerCount == 1) return _allObjectBallsPotted;
    final type = switch (player) {
      1 => BallType.red,
      2 => BallType.yellow,
      3 => BallType.blue,
      _ => BallType.purple,
    };
    return !balls.any((b) => b.type == type && !b.potted);
  }

  /// Records when each player first cleared their color.
  void _updateCleared() {
    for (var p = 1; p <= playerCount; p++) {
      if (!_clearedAt.containsKey(p) && _colorCleared(p)) {
        _clearedAt[p] = _potCounter;
      }
    }
  }

  /// Declares a winner once a cleared player also meets the 8-ball
  /// condition (if the rack has one). If several players are cleared, the
  /// one who cleared most recently wins. Only one win is declared per
  /// rack; afterwards play can continue for fun.
  void _checkWin() {
    if (_hasWinner) return;
    if (_hasEightBall && !_eightBallPotted) return;
    int? winner;
    var latest = -1;
    _clearedAt.forEach((player, order) {
      if (order > latest) {
        latest = order;
        winner = player;
      }
    });
    if (winner != null) {
      _hasWinner = true;
      winPlayer.value = winner;
      _winTimer = _winPopupTime;
    }
  }

  /// The player who owns [type]'s balls (matching the rack), or null for
  /// the cue ball and the neutral 8-ball.
  int? _ballOwner(BallType type) => switch (type) {
        BallType.red => 1,
        BallType.yellow => 2,
        BallType.blue => 3,
        BallType.purple => 4,
        _ => null,
      };

  void _respotCue(Ball cue) {
    var spot = headSpot.clone();
    while (_overlapsAnyBall(spot)) {
      spot = Vector2(spot.x - ballRadius * 1.5, spot.y);
    }
    cue.center = spot;
    cue.potted = false;
    cue.velocity = Vector2.zero();
    // Re-add if the ball is not an active child of the world. When the
    // respot happens in the same frame as the pot, the removal is only
    // queued (isMounted is still true); adding again cancels it.
    if (!cue.isMounted || cue.isRemoving) world.add(cue);
  }

  bool _overlapsAnyBall(Vector2 center) {
    return balls
        .any((b) => !b.potted && (b.center - center).length < ballRadius * 2);
  }

  void _resolveBallCollisions() {
    final live = balls.where((b) => !b.potted).toList();
    for (var i = 0; i < live.length; i++) {
      for (var j = i + 1; j < live.length; j++) {
        final a = live[i];
        final b = live[j];
        final delta = b.center - a.center;
        final dist = delta.length;
        if (dist >= ballRadius * 2 || dist == 0) continue;

        final n = delta / dist;

        // Separate the overlap evenly.
        final overlap = ballRadius * 2 - dist;
        a.center -= n * (overlap / 2);
        b.center += n * (overlap / 2);

        // Equal-mass elastic collision along the contact normal.
        final vn = (b.velocity - a.velocity).dot(n);
        if (vn < 0) {
          final impulse = vn * (1 + _ballRestitution) / 2;
          a.velocity += n * impulse;
          b.velocity -= n * impulse;
        }
      }
    }
  }

  // --- input: press the cue ball, drag away, release to shoot opposite ---

  /// Pointer currently aiming, if any. One shot at a time; events from
  /// other pointers are ignored so two fingers (or jittery clicks) can't
  /// corrupt the drag vector.
  int? _aimingPointerId;

  Vector2 _toWorld(Vector2 widgetPosition) =>
      camera.globalToLocal(widgetPosition);

  @override
  void onDragStart(int pointerId, DragStartInfo info) {
    if (_aimingPointerId != null || !canShoot) return;
    if (cueBall == null || !cueBall!.isMounted) return;

    final p = _toWorld(info.eventPosition.widget);
    if ((p - cueBall!.center).length <= ballRadius * 3) {
      _aimingPointerId = pointerId;
      aiming = true;
      dragStart = p;
      dragCurrent = p;
    }
  }

  @override
  void onDragUpdate(int pointerId, DragUpdateInfo info) {
    if (pointerId != _aimingPointerId) return;
    dragCurrent = _toWorld(info.eventPosition.widget);
  }

  @override
  void onDragEnd(int pointerId, DragEndInfo info) {
    if (pointerId != _aimingPointerId) return;
    _aimingPointerId = null;
    aiming = false;

    if (dragStart == null || dragCurrent == null) return;

    final pull = dragStart! - dragCurrent!; // shot direction is opposite the drag
    final dist = math.min(pull.length, maxDrag);
    if (dist >= minDrag && canShoot) {
      shoot(pull.normalized() * (dist / maxDrag * maxPower));
    }
  }

  /// Applies a shot to the cue ball and marks it as the active shot, so
  /// the turn resolves once the table comes to rest (see [update]).
  /// Public so tests can drive it directly.
  void shoot(Vector2 velocity) {
    final cue = cueBall;
    if (cue == null || cue.potted) return;
    cue.velocity = velocity;
    _shotActive = true;
    _pottedThisShot = 0; // a new shot is starting
  }

  @override
  void onDragCancel(int pointerId) {
    if (pointerId != _aimingPointerId) return;
    _aimingPointerId = null;
    aiming = false;
  }
}
