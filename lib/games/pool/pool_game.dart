import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';

/// The complete color palette of the pool table. Deliberately small and flat:
/// no gradients, no shading — every surface is a single solid fill.
abstract final class PoolPalette {
  static const background = Color(0xFF101820); // page behind the table
  static const felt = Color(0xFF2E9E5B); // cloth
  static const rail = Color(0xFF7A4E2D); // wooden cushions
  static const pocket = Color(0xFF15151A); // holes
  static const marker = Color(0xFFF5F5F0); // diamonds, lines, spots
  static const cue = Color(0xFFF5F5F0); // cue ball
  static const red = Color(0xFFD93A3A); // reds
  static const yellow = Color(0xFFF2C94C); // yellows
  static const eight = Color(0xFF26262B); // black
}

enum BallType { cue, red, yellow, eight }

extension BallTypeColor on BallType {
  Color get color => switch (this) {
        BallType.cue => PoolPalette.cue,
        BallType.red => PoolPalette.red,
        BallType.yellow => PoolPalette.yellow,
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

  final int playerCount;

  // --- table geometry (world units; the fixed viewport is 1280x720) ---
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

  bool aiming = false;
  Vector2? dragStart;
  Vector2? dragCurrent;
  double _rerackTimer = -1;

  bool get canShoot =>
      !aiming &&
      balls.every((b) => b.potted || b.velocity.length2 < _stopSpeed * _stopSpeed);

  bool get _allObjectBallsPotted =>
      !balls.any((b) => b.type != BallType.cue && !b.potted);

  @override
  Future<void> onLoad() async {
    world.add(TableComponent(feltRect: feltRect, pockets: pockets));
    world.add(AimOverlay(this)..priority = 100);
    rack();
  }

  /// Removes all balls and lays a fresh rack.
  void rack() {
    for (final ball in balls) {
      if (ball.isMounted) ball.removeFromParent();
    }
    balls.clear();
    _rerackTimer = -1;

    cueBall = _spawn(BallType.cue, headSpot);

    // Alternate reds and yellows, 8-ball in the middle of the third row.
    var i = 0;
    const gap = ballRadius * 2 + 0.5;
    final rowDx = math.sqrt(3) / 2 * gap;
    for (var row = 0; row < 5; row++) {
      for (var k = 0; k <= row; k++) {
        final type = i == 4
            ? BallType.eight
            : (i.isEven ? BallType.red : BallType.yellow);
        final center = Vector2(
          footSpot.x + row * rowDx,
          footSpot.y + (k - row / 2) * gap,
        );
        _spawn(type, center);
        i++;
      }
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
    if (_rerackTimer >= 0) {
      _rerackTimer -= dt;
      if (_rerackTimer <= 0) rack();
      return;
    }

    final h = math.min(dt, 1 / 30) / _substeps;
    for (var s = 0; s < _substeps; s++) {
      _step(h);
    }

    if (_allObjectBallsPotted) {
      _rerackTimer = 1.2; // brief pause, then a fresh rack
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
      _respotCue(ball);
    } else {
      ball.potted = true;
      ball.removeFromParent();
    }
  }

  void _respotCue(Ball cue) {
    var spot = headSpot.clone();
    while (_overlapsAnyBall(spot)) {
      spot = Vector2(spot.x - ballRadius * 1.5, spot.y);
    }
    cue.center = spot;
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

  Vector2 _toWorld(DragStartInfo info) => camera.globalToLocal(info.eventPosition.global);
  Vector2 _toWorldUpdate(DragUpdateInfo info) =>
      camera.globalToLocal(info.eventPosition.global);

  @override
  void onDragStart(int pointerId, DragStartInfo info) {
    if (!canShoot || cueBall == null || !cueBall!.isMounted) return;
    final p = _toWorld(info);
    if ((p - cueBall!.center).length <= ballRadius * 3) {
      aiming = true;
      dragStart = p;
      dragCurrent = p;
    }
  }

  @override
  void onDragUpdate(int pointerId, DragUpdateInfo info) {
    if (aiming) dragCurrent = _toWorldUpdate(info);
  }

  @override
  void onDragEnd(int pointerId, DragEndInfo info) {
    if (!aiming) return;
    aiming = false;

    final cue = cueBall;
    if (cue == null || dragStart == null || dragCurrent == null) return;

    final pull = dragStart! - dragCurrent!; // shot direction is opposite the drag
    final dist = math.min(pull.length, maxDrag);
    if (dist >= minDrag && canShoot) {
      cue.velocity = pull.normalized() * (dist / maxDrag * maxPower);
    }
  }

  @override
  void onDragCancel(int pointerId) {
    aiming = false;
  }
}
