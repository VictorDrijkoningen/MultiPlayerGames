import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import '../../player_colors.dart';

/// Dots and boxes palette: flat fills only, same design language as the
/// other games.
abstract final class DotsBoxesPalette {
  static const background = Color(0xFF101820); // page behind the board
  static const panel = Color(0xFF26262B); // board panel
  static const dot = Color(0xFFF5F5F0); // dots
  static const freeEdge = Color(0xFF55555C); // unclaimed lines
}

/// Dots and boxes for 2-4 players on one shared touchscreen.
///
/// Players take turns tapping a line between two neighbouring dots; the
/// line is drawn in the current player's color. Completing the fourth
/// side of a box claims it for that player (1 point per box) and earns
/// another turn. When every box is claimed, the highest score wins.
class DotsAndBoxesGame extends FlameGame with MultiTouchTapDetector {
  DotsAndBoxesGame({required this.playerCount}) {
    camera = CameraComponent.withFixedResolution(
      width: viewportWidth,
      height: viewportHeight,
      world: world,
    );
    camera.viewfinder.anchor = Anchor.topLeft;
  }

  final int playerCount;

  // --- board geometry (world units; fixed viewport is 1280x720) ---
  static const double viewportWidth = 1280;
  static const double viewportHeight = 720;
  static const int boxCols = 7;
  static const int boxRows = 5;
  static const int boxCount = boxCols * boxRows;
  static const int edgeCount =
      (boxRows + 1) * boxCols + boxRows * (boxCols + 1);
  static const double cell = 90;
  /// Space reserved at the top for the score bar and floating buttons, so
  /// the board never slides underneath them.
  static const double _topInset = 110;
  static const double _tapTolerance = 26;

  static const int _horizontalEdgeCount = (boxRows + 1) * boxCols;

  /// The player whose turn it is (1-based).
  final ValueNotifier<int> turnPlayer = ValueNotifier(1);

  /// Boxes claimed per player (1-based), for the screen to display.
  final ValueNotifier<Map<int, int>> score = ValueNotifier({});

  /// The player with the most boxes when the board is full, or null for
  /// a draw (or while the game is running).
  final ValueNotifier<int?> roundWinner = ValueNotifier(null);

  /// Whether the board is full and the result is being shown.
  final ValueNotifier<bool> roundOver = ValueNotifier(false);

  /// Owner per edge and per box: 0 = unclaimed, otherwise the player.
  final List<int> _edgeOwner = List.filled(edgeCount, 0);
  final List<int> _boxOwner = List.filled(boxCount, 0);

  double _roundEndTimer = -1;

  @override
  Color backgroundColor() => DotsBoxesPalette.background;

  @override
  Future<void> onLoad() async {
    world.add(_TurnBackground(this));
    world.add(_BoardOverlay(this));
    reset();
  }

  /// Restarts the game: fresh board, player 1 to play, zero score.
  void reset() {
    _edgeOwner.setAll(0, List.filled(edgeCount, 0));
    _boxOwner.setAll(0, List.filled(boxCount, 0));
    turnPlayer.value = 1;
    score.value = {for (var p = 1; p <= playerCount; p++) p: 0};
    roundWinner.value = null;
    roundOver.value = false;
    _roundEndTimer = -1;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (roundOver.value) {
      _roundEndTimer -= math.min(dt, 1 / 30);
      if (_roundEndTimer <= 0) reset();
    }
  }

  // --- geometry, public so tests and overlays can use it ---

  Vector2 dotCenter(int row, int col) {
    final startX = (viewportWidth - boxCols * cell) / 2;
    // Center the grid in the space below the score bar.
    final startY =
        _topInset + (viewportHeight - _topInset - boxRows * cell) / 2;
    return Vector2(startX + col * cell, startY + row * cell);
  }

  (Vector2, Vector2) edgeEndpoints(int edge) {
    if (edge < _horizontalEdgeCount) {
      final r = edge ~/ boxCols;
      final c = edge % boxCols;
      return (dotCenter(r, c), dotCenter(r, c + 1));
    }
    final v = edge - _horizontalEdgeCount;
    final r = v ~/ (boxCols + 1);
    final c = v % (boxCols + 1);
    return (dotCenter(r, c), dotCenter(r + 1, c));
  }

  Vector2 edgeCenter(int edge) {
    final (a, b) = edgeEndpoints(edge);
    return (a + b) / 2;
  }

  int edgeOwner(int edge) => _edgeOwner[edge];

  int boxOwner(int box) => _boxOwner[box];

  Rect boxRect(int box) {
    final r = box ~/ boxCols;
    final c = box % boxCols;
    final topLeft = dotCenter(r, c);
    return Rect.fromLTWH(topLeft.x, topLeft.y, cell, cell);
  }

  // --- input ---

  /// Claims the nearest free edge to [worldPos], if within tapping
  /// distance. Public so tests can drive it directly.
  void tapAt(Vector2 worldPos) {
    if (roundOver.value) return;
    var best = -1;
    var bestDist = _tapTolerance;
    for (var e = 0; e < edgeCount; e++) {
      if (_edgeOwner[e] != 0) continue;
      final (a, b) = edgeEndpoints(e);
      final d = _distanceToSegment(worldPos, a, b);
      if (d <= bestDist) {
        bestDist = d;
        best = e;
      }
    }
    if (best >= 0) _claimEdge(best);
  }

  @override
  void onTapUp(int pointerId, TapUpInfo info) {
    tapAt(camera.globalToLocal(info.eventPosition.widget));
  }

  static double _distanceToSegment(Vector2 p, Vector2 a, Vector2 b) {
    final edge = b - a;
    final t = ((p - a).dot(edge) / edge.length2).clamp(0.0, 1.0).toDouble();
    return (p - (a + edge * t)).length;
  }

  void _claimEdge(int edge) {
    final player = turnPlayer.value;
    _edgeOwner[edge] = player;

    var completed = 0;
    for (final box in _boxesTouching(edge)) {
      if (_boxOwner[box] == 0 && _boxComplete(box)) {
        _boxOwner[box] = player;
        completed++;
      }
    }
    if (completed > 0) {
      final current = Map<int, int>.of(score.value);
      current[player] = (current[player] ?? 0) + completed;
      score.value = current;
      // Claiming boxes earns another turn; otherwise play passes on.
    } else {
      turnPlayer.value = turnPlayer.value % playerCount + 1;
    }

    if (_boxOwner.every((owner) => owner != 0)) _endRound();
  }

  /// The boxes (0 or 2) sharing [edge].
  List<int> _boxesTouching(int edge) {
    final boxes = <int>[];
    if (edge < _horizontalEdgeCount) {
      final r = edge ~/ boxCols;
      final c = edge % boxCols;
      if (r > 0) boxes.add((r - 1) * boxCols + c); // box above
      if (r < boxRows) boxes.add(r * boxCols + c); // box below
    } else {
      final v = edge - _horizontalEdgeCount;
      final r = v ~/ (boxCols + 1);
      final c = v % (boxCols + 1);
      if (c > 0) boxes.add(r * boxCols + c - 1); // box to the left
      if (c < boxCols) boxes.add(r * boxCols + c); // box to the right
    }
    return boxes;
  }

  bool _boxComplete(int box) {
    final r = box ~/ boxCols;
    final c = box % boxCols;
    final top = r * boxCols + c;
    final bottom = (r + 1) * boxCols + c;
    final left = _horizontalEdgeCount + r * (boxCols + 1) + c;
    return _edgeOwner[top] != 0 &&
        _edgeOwner[bottom] != 0 &&
        _edgeOwner[left] != 0 &&
        _edgeOwner[left + 1] != 0;
  }

  void _endRound() {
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
    _roundEndTimer = 3.0; // leave time to admire the finished board
  }
}

/// Fills the viewport with the current player's color, behind the board.
class _TurnBackground extends RectangleComponent {
  _TurnBackground(this.game)
      : super(
          position: Vector2.zero(),
          size: Vector2(
            DotsAndBoxesGame.viewportWidth,
            DotsAndBoxesGame.viewportHeight,
          ),
          priority: -100,
        );

  final DotsAndBoxesGame game;

  @override
  void update(double dt) {
    super.update(dt);
    paint.color = PlayerColors.of(game.turnPlayer.value);
  }
}

/// Draws the board panel, claimed boxes, the lines and the dots.
class _BoardOverlay extends Component {
  _BoardOverlay(this.game);

  final DotsAndBoxesGame game;

  @override
  void render(Canvas canvas) {
    final gridWidth = DotsAndBoxesGame.boxCols * DotsAndBoxesGame.cell;
    final gridHeight = DotsAndBoxesGame.boxRows * DotsAndBoxesGame.cell;
    final first = game.dotCenter(0, 0);
    final panel = Rect.fromLTWH(
      first.x - 40,
      first.y - 40,
      gridWidth + 80,
      gridHeight + 80,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(panel, const Radius.circular(16)),
      Paint()..color = DotsBoxesPalette.panel,
    );

    // Claimed boxes, filled in their owner's color.
    for (var b = 0; b < DotsAndBoxesGame.boxCount; b++) {
      final owner = game.boxOwner(b);
      if (owner == 0) continue;
      canvas.drawRect(
        game.boxRect(b),
        Paint()..color = PlayerColors.of(owner),
      );
    }

    // Lines: thin grey while free, thick in the player's color once claimed.
    for (var e = 0; e < DotsAndBoxesGame.edgeCount; e++) {
      final (a, b) = game.edgeEndpoints(e);
      final owner = game.edgeOwner(e);
      canvas.drawLine(
        a.toOffset(),
        b.toOffset(),
        Paint()
          ..color = owner == 0
              ? DotsBoxesPalette.freeEdge
              : PlayerColors.of(owner)
          ..strokeWidth = owner == 0 ? 3 : 8
          ..strokeCap = StrokeCap.round,
      );
    }

    // Dots on top of everything.
    final dotPaint = Paint()..color = DotsBoxesPalette.dot;
    for (var r = 0; r <= DotsAndBoxesGame.boxRows; r++) {
      for (var c = 0; c <= DotsAndBoxesGame.boxCols; c++) {
        canvas.drawCircle(game.dotCenter(r, c).toOffset(), 7, dotPaint);
      }
    }
  }
}
