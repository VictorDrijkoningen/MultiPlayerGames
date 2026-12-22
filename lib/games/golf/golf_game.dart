import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import '../../player_colors.dart';

/// Golf palette: few flat colors, no shading — same design language as pool.
abstract final class GolfPalette {
  static const background = Color(0xFF101820); // page behind the course
  static const field = Color(0xFF58A15C); // green
  static const wall = Color(0xFF24512F); // boundary
  static const obstacle = Color(0xFF3C3C44); // solid dark grey blocks
  static const sand = Color(0xFFD9C27A); // sand traps: slow zones
  static const hole = Color(0xFF15151A); // cup
  static const marker = Color(0xFFF5F5F0); // flag, tee ring, aim lines
}

/// One player's golf ball.
class GolfBall extends CircleComponent {
  GolfBall({
    required this.player,
    required Vector2 center,
    required double radius,
  }) : super(
          radius: radius,
          paint: Paint()..color = PlayerColors.of(player),
          // Above the flat course overlay, below the aim lines.
          priority: 10,
        ) {
    this.center = center;
  }

  /// 1-based player number; the ball color follows [PlayerColors].
  final int player;
  Vector2 velocity = Vector2.zero();
  bool sunk = false;

  /// Whether the ball was over the cup in the previous substep, so the
  /// capture test only fires once per approach (see [_checkHole]).
  bool overHole = false;
}

/// A single drag gesture: one pointer steering one ball, pull-back style.
class _BallDrag {
  _BallDrag({required this.ball, required this.start});
  final GolfBall ball;
  Vector2 start;
  late Vector2 current;
}

/// A solid rock: a closed polygon of 5-8 vertices, star-shaped around its
/// center (vertices ordered by angle) so it never self-intersects.
class Obstacle {
  Obstacle(this.vertices) : bounds = _boundsOf(vertices);

  final List<Vector2> vertices;

  /// Axis-aligned bounding box, for broad-phase checks.
  final Rect bounds;

  static Rect _boundsOf(List<Vector2> vertices) {
    final xs = vertices.map((v) => v.x);
    final ys = vertices.map((v) => v.y);
    return Rect.fromLTRB(
      xs.reduce(math.min),
      ys.reduce(math.min),
      xs.reduce(math.max),
      ys.reduce(math.max),
    );
  }

  /// Closest point on the polygon's boundary to [p].
  static Vector2 closestPointOn(List<Vector2> vertices, Vector2 p) {
    var best = vertices[0];
    var bestDist = double.infinity;
    for (var i = 0; i < vertices.length; i++) {
      final a = vertices[i];
      final b = vertices[(i + 1) % vertices.length];
      final edge = b - a;
      final t = ((p - a).dot(edge) / edge.length2).clamp(0.0, 1.0).toDouble();
      final candidate = a + edge * t;
      final d = (candidate - p).length2;
      if (d < bestDist) {
        bestDist = d;
        best = candidate;
      }
    }
    return best;
  }

  /// Ray-casting point-in-polygon test (works for non-convex shapes).
  static bool containsPoint(List<Vector2> vertices, Vector2 p) {
    var inside = false;
    for (var i = 0, j = vertices.length - 1; i < vertices.length; j = i++) {
      final a = vertices[i];
      final b = vertices[j];
      if ((a.y > p.y) != (b.y > p.y) &&
          p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) {
        inside = !inside;
      }
    }
    return inside;
  }
}

/// 2D golf for 2-4 players on one shared device, same mechanics as pool:
/// press your ball, drag away from the hole, release to shoot. Randomly
/// generated course; tee and hole are shared by every player. Every player
/// plays with their own [PlayerColors] ball and can shoot simultaneously.
class GolfGame extends FlameGame with MultiTouchDragDetector {
  GolfGame({required this.playerCount, int? seed})
      : _random = math.Random(seed) {
    camera = CameraComponent.withFixedResolution(
      width: 1280,
      height: 720,
      world: world,
    );
    camera.viewfinder.anchor = Anchor.topLeft;
  }

  final int playerCount;
  final math.Random _random;

  /// Stroke counts per player (1-based), for the screen to display.
  final ValueNotifier<Map<int, int>> strokes = ValueNotifier({});

  // --- course geometry (world units; fixed viewport is 1280x720) ---
  static const double wallThickness = 14;
  static const double ballRadius = 12;
  static const double holeRadius = 20;
  static final Rect fieldRect = Rect.fromLTWH(120, 100, 1040, 520);

  // --- physics tuning ---
  static const double _friction = 0.9; // grass is slower than pool cloth
  static const double _sandFriction = 3.5; // sand kills most of the speed
  static const double _stopSpeed = 6;
  static const double _wallRestitution = 0.75;
  static const double _ballRestitution = 0.9;
  static const double captureSpeed = 220; // fast balls roll over the hole
  static const int _substeps = 4;

  // --- shooting tuning ---
  static const double maxDrag = 260;
  static const double minDrag = 12;
  static const double maxPower = 1200;

  late Vector2 tee;
  late Vector2 hole;
  List<Obstacle> obstacles = [];

  /// Slow zones: balls inside them decay much faster than on grass.
  List<Rect> sandTraps = [];

  final List<GolfBall> balls = [];
  final Map<int, _BallDrag> _drags = {};
  double _newCourseTimer = -1;

  bool get _allSunk => balls.isNotEmpty && balls.every((b) => b.sunk);

  @override
  Future<void> onLoad() async {
    newCourse();
    world.add(_CourseOverlay(this)..priority = 0);
    world.add(_FlagOverlay(this)..priority = 20);
    world.add(_AimOverlay(this)..priority = 100);
  }

  /// Generates a fresh random course and tees off player 1. Each next
  /// player's ball spawns once the previous ball has been shot and has
  /// come to a stop (see [_maybeSpawnNext]), so balls never stack on the
  /// tee and never collide on the first hit.
  void newCourse() {
    for (final ball in balls) {
      if (ball.isMounted) ball.removeFromParent();
    }
    balls.clear();
    _drags.clear();
    _nextPlayer = 1;
    _newCourseTimer = -1;
    strokes.value = {for (var p = 1; p <= playerCount; p++) p: 0};

    _generateCourse();
    _spawnNext();
  }

  /// Next player to tee off (1-based); > playerCount once everyone is out.
  int _nextPlayer = 1;

  void _spawnNext() {
    if (_nextPlayer > playerCount) return;
    final ball = GolfBall(
      player: _nextPlayer,
      center: tee.clone(),
      radius: ballRadius,
    );
    _nextPlayer++;
    balls.add(ball);
    world.add(ball);
  }

  /// Spawns the next player's ball as soon as the newest ball has been
  /// played (at least one stroke) and is at rest — including when it sank.
  void _maybeSpawnNext() {
    if (_nextPlayer > playerCount || balls.isEmpty) return;
    final last = balls.last;
    final played = (strokes.value[last.player] ?? 0) > 0;
    if (played && last.velocity.isZero()) _spawnNext();
  }

  /// Random tee and hole, far apart, plus solid rock obstacles and sand
  /// traps that never block the tee or the hole.
  void _generateCourse() {
    const margin = 90.0;
    final inset = fieldRect.deflate(margin);
    final minDistance = fieldRect.width * 0.5;

    do {
      tee = _randomPointIn(inset);
      hole = _randomPointIn(inset);
    } while ((tee - hole).length < minDistance);

    obstacles = [];
    final wanted = 2 + _random.nextInt(3); // 2-4 rocks
    for (var attempt = 0; attempt < 100 && obstacles.length < wanted; attempt++) {
      final obstacle = _randomObstacle(inset);
      final clearOfTee = !obstacle.bounds
          .inflate(ballRadius * 6)
          .contains(tee.toOffset());
      final clearOfHole = !obstacle.bounds
          .inflate(holeRadius + ballRadius * 6)
          .contains(hole.toOffset());
      final clearOfOthers = obstacles.every(
        (o) => !o.bounds.inflate(40).overlaps(obstacle.bounds),
      );
      if (clearOfTee && clearOfHole && clearOfOthers) {
        obstacles.add(obstacle);
      }
    }

    // Sand traps: pass-through zones (no collision), kept clear of the
    // tee, the hole and the solid obstacles.
    sandTraps = [];
    final wantedSand = 2 + _random.nextInt(3);
    for (var attempt = 0; attempt < 100 && sandTraps.length < wantedSand; attempt++) {
      final w = 80.0 + _random.nextDouble() * 180;
      final h = 60.0 + _random.nextDouble() * 120;
      final rect = Rect.fromLTWH(
        inset.left + _random.nextDouble() * (inset.width - w),
        inset.top + _random.nextDouble() * (inset.height - h),
        w,
        h,
      );
      final clearOfTee = !rect.inflate(ballRadius * 4).contains(tee.toOffset());
      final clearOfHole =
          !rect.inflate(holeRadius + ballRadius * 4).contains(hole.toOffset());
      final clearOfObstacles = obstacles.every(
        (o) => !o.bounds.inflate(20).overlaps(rect),
      );
      final clearOfOthers = sandTraps.every(
        (o) => !o.inflate(30).overlaps(rect),
      );
      if (clearOfTee && clearOfHole && clearOfObstacles && clearOfOthers) {
        sandTraps.add(rect);
      }
    }
  }

  Vector2 _randomPointIn(Rect rect) => Vector2(
        rect.left + _random.nextDouble() * rect.width,
        rect.top + _random.nextDouble() * rect.height,
      );

  /// A rock-like polygon: 5-8 vertices spaced around a jittered ellipse.
  /// Angles stay in order and radii vary, so the shape is star-shaped
  /// around its center and never self-intersects.
  Obstacle _randomObstacle(Rect area) {
    final sides = 5 + _random.nextInt(4); // 5-8 sides
    final rx = 45.0 + _random.nextDouble() * 75;
    final ry = 40.0 + _random.nextDouble() * 60;
    final center = Vector2(
      area.left + rx + _random.nextDouble() * (area.width - 2 * rx),
      area.top + ry + _random.nextDouble() * (area.height - 2 * ry),
    );
    final step = 2 * math.pi / sides;
    final vertices = [
      for (var i = 0; i < sides; i++)
        center +
            Vector2(
              math.cos(i * step + _jitter(step)) * rx * _radiusScale(),
              math.sin(i * step + _jitter(step)) * ry * _radiusScale(),
            ),
    ];
    return Obstacle(vertices);
  }

  /// Half a step of angle jitter, so vertex order is preserved.
  double _jitter(double step) => (_random.nextDouble() - 0.5) * step * 0.6;

  double _radiusScale() => 0.7 + _random.nextDouble() * 0.55;

  @override
  void update(double dt) {
    super.update(dt);
    if (_newCourseTimer >= 0) {
      _newCourseTimer -= dt;
      if (_newCourseTimer <= 0) newCourse();
      return;
    }

    final h = math.min(dt, 1 / 30) / _substeps;
    for (var s = 0; s < _substeps; s++) {
      _step(h);
    }
    _maybeSpawnNext();

    if (_allSunk) {
      _newCourseTimer = 1.5; // brief pause to see the last ball drop
    }
  }

  void _step(double h) {
    for (final ball in balls) {
      if (ball.sunk || ball.velocity.isZero()) continue;

      ball.center += ball.velocity * h;
      _bounceOffWalls(ball);
      _collideObstacles(ball);
      _checkHole(ball);

      final friction =
          _inSand(ball.center) ? _sandFriction : _friction;
      ball.velocity *= math.exp(-friction * h);
      if (ball.velocity.length < _stopSpeed) {
        ball.velocity = Vector2.zero();
      }
    }
    _resolveBallCollisions();
  }

  bool _inSand(Vector2 center) {
    final offset = center.toOffset();
    return sandTraps.any((rect) => rect.contains(offset));
  }

  void _bounceOffWalls(GolfBall ball) {
    final r = ballRadius;
    final wall = fieldRect.deflate(-wallThickness);
    final min = wall.topLeft.toVector2() + Vector2.all(r);
    final max = wall.bottomRight.toVector2() - Vector2.all(r);

    if (ball.center.x < min.x) {
      ball.center.x = min.x;
      if (ball.velocity.x < 0) ball.velocity.x = -ball.velocity.x * _wallRestitution;
    } else if (ball.center.x > max.x) {
      ball.center.x = max.x;
      if (ball.velocity.x > 0) ball.velocity.x = -ball.velocity.x * _wallRestitution;
    }
    if (ball.center.y < min.y) {
      ball.center.y = min.y;
      if (ball.velocity.y < 0) ball.velocity.y = -ball.velocity.y * _wallRestitution;
    } else if (ball.center.y > max.y) {
      ball.center.y = max.y;
      if (ball.velocity.y > 0) ball.velocity.y = -ball.velocity.y * _wallRestitution;
    }
  }

  /// Circle-vs-polygon: push the ball out through the closest edge and
  /// reflect the velocity along the contact normal.
  void _collideObstacles(GolfBall ball) {
    for (final obstacle in obstacles) {
      if (!obstacle.bounds
          .inflate(ballRadius)
          .contains(ball.center.toOffset())) {
        continue;
      }

      final closest =
          Obstacle.closestPointOn(obstacle.vertices, ball.center);
      final inside = Obstacle.containsPoint(obstacle.vertices, ball.center);
      final delta = ball.center - closest;
      final distance = delta.length;

      final Vector2 normal;
      if (distance == 0) {
        // Center exactly on the boundary: push along the first edge normal.
        final edge =
            obstacle.vertices[1] - obstacle.vertices[0];
        normal = Vector2(edge.y, -edge.x).normalized();
        ball.center += normal * ballRadius;
      } else if (inside) {
        // Travel to the boundary, then out by the ball radius.
        normal = -delta / distance;
        ball.center += normal * (distance + ballRadius);
      } else if (distance < ballRadius) {
        // The ball's edge overlaps the outline: undo the overlap.
        normal = delta / distance;
        ball.center += normal * (ballRadius - distance);
      } else {
        // Inside the padded bounding box but not actually touching the
        // rock: no contact, so no push and no bounce.
        continue;
      }

      final vn = ball.velocity.dot(normal);
      if (vn < 0) {
        ball.velocity -= normal * (vn * (1 + _wallRestitution));
      }
    }
  }

  /// The hole only captures slow balls; fast ones roll over (with a bit
  /// of rim friction). The speed test happens once, when the ball reaches
  /// the cup — not on every substep — so a fast ball cannot be dragged
  /// down while it is crossing, no matter how long the crossing takes.
  void _checkHole(GolfBall ball) {
    final overHole = (ball.center - hole).length < holeRadius;
    if (overHole && !ball.overHole) {
      if (ball.velocity.length < captureSpeed) {
        ball.sunk = true;
        ball.velocity = Vector2.zero();
        ball.removeFromParent();
      } else {
        ball.velocity *= 0.85; // clipped the lip of the cup
      }
    }
    ball.overHole = overHole;
  }

  void _resolveBallCollisions() {
    final live = balls.where((b) => !b.sunk).toList();
    for (var i = 0; i < live.length; i++) {
      for (var j = i + 1; j < live.length; j++) {
        final a = live[i];
        final b = live[j];
        final delta = b.center - a.center;
        final dist = delta.length;
        if (dist >= ballRadius * 2 || dist == 0) continue;

        final n = delta / dist;
        final overlap = ballRadius * 2 - dist;
        a.center -= n * (overlap / 2);
        b.center += n * (overlap / 2);

        final vn = (b.velocity - a.velocity).dot(n);
        if (vn < 0) {
          final impulse = vn * (1 + _ballRestitution) / 2;
          a.velocity += n * impulse;
          b.velocity -= n * impulse;
        }
      }
    }
  }

  /// Applies a shot to [ball] and counts the stroke. Used by the drag
  /// handler; public so tests can drive it directly.
  void shoot(GolfBall ball, Vector2 velocity) {
    if (ball.sunk) return;
    ball.velocity = velocity;
    final current = Map<int, int>.of(strokes.value);
    current[ball.player] = (current[ball.player] ?? 0) + 1;
    strokes.value = current;
  }

  // --- input: each pointer steers its own (stopped, unsunk) ball ---

  Vector2 _toWorld(Vector2 widgetPosition) =>
      camera.globalToLocal(widgetPosition);

  @override
  void onDragStart(int pointerId, DragStartInfo info) {
    final p = _toWorld(info.eventPosition.widget);

    GolfBall? nearest;
    var nearestDist = double.infinity;
    for (final ball in balls) {
      if (ball.sunk || !ball.velocity.isZero()) continue;
      final claimed = _drags.values.any((d) => d.ball == ball);
      if (claimed) continue;
      final dist = (p - ball.center).length;
      if (dist <= ballRadius * 3 && dist < nearestDist) {
        nearest = ball;
        nearestDist = dist;
      }
    }
    if (nearest != null) {
      _drags[pointerId] = _BallDrag(ball: nearest, start: p)..current = p;
    }
  }

  @override
  void onDragUpdate(int pointerId, DragUpdateInfo info) {
    _drags[pointerId]?.current = _toWorld(info.eventPosition.widget);
  }

  @override
  void onDragEnd(int pointerId, DragEndInfo info) {
    final drag = _drags.remove(pointerId);
    if (drag == null) return;

    final pull = drag.start - drag.current; // shot is opposite the drag
    final dist = math.min(pull.length, maxDrag);
    if (dist >= minDrag && drag.ball.velocity.isZero() && !drag.ball.sunk) {
      shoot(drag.ball, pull.normalized() * (dist / maxDrag * maxPower));
    }
  }

  @override
  void onDragCancel(int pointerId) {
    _drags.remove(pointerId);
  }
}

/// Draws the course: green field, boundary walls, sand obstacles, the hole
/// with its flag, and the tee ring. All flat fills.
class _CourseOverlay extends Component {
  _CourseOverlay(this.game);

  final GolfGame game;

  @override
  void render(Canvas canvas) {
    final field = GolfGame.fieldRect;

    // Boundary walls (outside the field rect) and the green itself.
    canvas.drawRect(
      field.deflate(-GolfGame.wallThickness),
      Paint()..color = GolfPalette.wall,
    );
    canvas.drawRect(field, Paint()..color = GolfPalette.field);

    // Sand traps (slow zones), then the solid dark grey rocks.
    final sandPaint = Paint()..color = GolfPalette.sand;
    for (final rect in game.sandTraps) {
      canvas.drawRect(rect, sandPaint);
    }
    final obstaclePaint = Paint()..color = GolfPalette.obstacle;
    for (final obstacle in game.obstacles) {
      final path = Path()
        ..addPolygon(
          obstacle.vertices.map((v) => v.toOffset()).toList(),
          true,
        );
      canvas.drawPath(path, obstaclePaint);
    }

    // Hole. (The flag is drawn by _FlagOverlay, above the balls.)
    canvas.drawCircle(
      game.hole.toOffset(),
      GolfGame.holeRadius,
      Paint()..color = GolfPalette.hole,
    );

    // Tee ring.
    canvas.drawCircle(
      game.tee.toOffset(),
      GolfGame.ballRadius + 6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = GolfPalette.marker.withValues(alpha: 0.4),
    );
  }
}

/// Draws the hole's flag above the moving balls (priority 20).
class _FlagOverlay extends Component {
  _FlagOverlay(this.game);

  final GolfGame game;

  @override
  void render(Canvas canvas) {
    final flagPaint = Paint()..strokeWidth = 3..color = GolfPalette.marker;
    final flagTop = Offset(game.hole.x, game.hole.y - 34);
    canvas.drawLine(game.hole.toOffset(), flagTop, flagPaint);
    final flagPath = Path()
      ..moveTo(flagTop.dx, flagTop.dy)
      ..lineTo(flagTop.dx + 22, flagTop.dy + 7)
      ..lineTo(flagTop.dx, flagTop.dy + 14)
      ..close();
    canvas.drawPath(flagPath, flagPaint);
  }
}

/// Aiming feedback for every active drag simultaneously.
class _AimOverlay extends Component {
  _AimOverlay(this.game);

  final GolfGame game;

  @override
  void render(Canvas canvas) {
    for (final drag in game._drags.values) {
      final dragVector = drag.current - drag.start;
      if (dragVector.length < 2) continue;

      final pullLength = dragVector.length.clamp(0.0, GolfGame.maxDrag);
      final clampedPull = dragVector.normalized() * pullLength;

      // Pull-back stub behind the ball.
      canvas.drawLine(
        drag.ball.center.toOffset(),
        (drag.ball.center + clampedPull).toOffset(),
        Paint()
          ..strokeWidth = 3
          ..color = GolfPalette.marker.withValues(alpha: 0.3),
      );

      // Projected shot line, opposite the drag.
      final power = pullLength / GolfGame.maxDrag;
      final shotLine = -clampedPull.normalized() * (70 + 240 * power);
      canvas.drawLine(
        drag.ball.center.toOffset(),
        (drag.ball.center + shotLine).toOffset(),
        Paint()
          ..strokeWidth = 3
          ..color = GolfPalette.marker.withValues(alpha: 0.8),
      );
    }
  }
}
