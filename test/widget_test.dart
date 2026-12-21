import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:multiplayer_games/games/game_registry.dart';
import 'package:multiplayer_games/games/fish/fish_game.dart';
import 'package:multiplayer_games/games/golf/golf_game.dart';
import 'package:multiplayer_games/games/pool/pool_game.dart';
import 'package:multiplayer_games/player_colors.dart';
import 'package:multiplayer_games/screens/pool_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flame/game.dart';

import 'package:multiplayer_games/main.dart';
import 'package:multiplayer_games/screens/main_menu_screen.dart';
import 'package:multiplayer_games/screens/settings_screen.dart';
import 'package:multiplayer_games/settings/settings_controller.dart';

Future<SettingsController> _makeController(
    {Map<String, Object> stored = const {}}) async {
  SharedPreferences.setMockInitialValues(stored);
  final prefs = await SharedPreferences.getInstance();
  final controller = SettingsController(prefs);
  await controller.load();
  return controller;
}

Future<void> _pumpApp(WidgetTester tester,
    {Map<String, Object> stored = const {}}) async {
  final controller = await _makeController(stored: stored);
  await tester.pumpWidget(MultiPlayerGamesApp(settings: controller));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('main menu shows player count options and settings', (tester) async {
    await _pumpApp(tester);

    expect(find.text('MultiPlayerGames'), findsOneWidget);
    expect(find.text('1 player'), findsOneWidget);
    expect(find.text('2 players'), findsOneWidget);
    expect(find.text('3 players'), findsOneWidget);
    expect(find.text('4 players'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('background falls back to gradient when asset is missing', (tester) async {
    await _pumpApp(tester);

    expect(find.byType(MainMenuScreen), findsOneWidget);
    expect(find.text('How many players on this device?'), findsOneWidget);
  });

  testWidgets('settings screen reflects stored values and persists changes',
      (tester) async {
    final controller = await _makeController(
        stored: {'sound': false, 'haptics': true});
    await tester.pumpWidget(MultiPlayerGamesApp(settings: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    final switches =
        tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).toList();
    expect(switches[0].value, isFalse); // sound was stored as false
    expect(switches[1].value, isTrue); // haptics stored true

    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    expect(controller.sound, isTrue);
  });

  test('changed settings are written to storage', () async {
    final controller = await _makeController();
    await controller.setSound(false);
    await controller.setHaptics(false);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('sound'), isFalse);
    expect(prefs.getBool('haptics'), isFalse);
  });

  test('player colors are configurable, persisted, and applied globally',
      () async {
    expect(PlayerColors.of(1), PlayerColors.defaults[0]);

    final controller = await _makeController();
    await controller.setPlayerColor(1, const Color(0xFF123456));
    await controller.setPlayerColor(4, const Color(0xFFABCDEF));

    expect(controller.playerColor(1), const Color(0xFF123456));
    expect(controller.playerColor(4), const Color(0xFFABCDEF));
    // The global palette picks the change up immediately.
    expect(PlayerColors.of(1), const Color(0xFF123456));
    expect(PlayerColors.of(4), const Color(0xFFABCDEF));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('playerColor1'), 0xFF123456);
    expect(prefs.getInt('playerColor4'), 0xFFABCDEF);

    // Loading applies the stored colors...
    await _makeController(
        stored: {'playerColor2': 0xFF654321});
    expect(PlayerColors.of(2), const Color(0xFF654321));
    // ...and resets players without stored values to the defaults.
    expect(PlayerColors.of(1), PlayerColors.defaults[0]);
  });

  testWidgets('settings screen lists a color row per player', (tester) async {
    final controller = await _makeController();
    await tester.pumpWidget(MultiPlayerGamesApp(settings: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Player colors'), findsOneWidget);
    expect(find.text('Player 1'), findsOneWidget);
    expect(find.text('Player 4'), findsOneWidget);
  });

  testWidgets('game hub filters games by player count', (tester) async {
    await _pumpApp(tester);

    // Golf supports 2-4 players: choosing 1 must hide it.
    await tester.tap(find.text('1 player'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('1 player — choose a game'), findsOneWidget);
    expect(find.text('Pool'), findsOneWidget);
    expect(find.text('Golf'), findsNothing);
  });

  testWidgets('game hub lays out games as a wrapping grid on tablets', (tester) async {
    tester.view.physicalSize = const Size(1024, 1366);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pumpApp(tester);

    await tester.tap(find.text('2 players'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    // Both tiles visible at once, side by side (different x), not stacked.
    final poolTile = tester.getRect(find.text('Pool'));
    final golfTile = tester.getRect(find.text('Golf'));
    expect(poolTile.left, lessThan(golfTile.left));
    expect(poolTile.top, golfTile.top);
  });

  testWidgets('full flow: player count, game choice, game screen', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.text('2 players'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('2 players — choose a game'), findsOneWidget);
    expect(find.text('Pool'), findsOneWidget);
    expect(find.text('Golf'), findsOneWidget);

    await tester.tap(find.text('Pool'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    // The game hub leads to the instructions screen first...
    expect(find.text('Play'), findsOneWidget);
    expect(find.byType(PoolScreen), findsNothing);

    // ...and its button starts the game directly.
    await tester.tap(find.text('Play'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(PoolScreen), findsOneWidget);
  });

  test('instructions text changes with the selected player count', () {
    final pool = gameRegistry.firstWhere((g) => g.id == 'pool');
    expect(pool.instructions(1), isNot(pool.instructions(2)));
    expect(pool.instructions(3), isNot(pool.instructions(4)));
    expect(pool.instructions(2), contains('red'));
    expect(pool.instructions(4), contains('purple'));

    final golf = gameRegistry.firstWhere((g) => g.id == 'golf');
    expect(golf.instructions(2), isNot(golf.instructions(4)));
    expect(golf.instructions(4), contains('purple'));
  });

  testWidgets('pointer-to-world mapping accounts for letterboxing', (tester) async {
    final game = PoolGame(playerCount: 2);
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump(const Duration(milliseconds: 100));

    // Default test surface is 800x600; the fixed 1280x720 viewport scales
    // by 0.625 and letterboxes 75px top and bottom. A canvas point of
    // (400, 85) must map to world (640, 10/0.625 = 16).
    final world = game.camera.globalToLocal(Vector2(400, 85));
    expect(world.x, closeTo(640, 0.5));
    expect(world.y, closeTo(16, 0.5));
  });

  Future<PoolGame> pumpPoolAt(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final game = PoolGame(playerCount: 2);
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump(const Duration(milliseconds: 100));
    return game;
  }

  testWidgets('pool game adapts to any screen size', (tester) async {
    const sizes = {
      'portrait phone': Size(360, 740),
      'landscape phone': Size(740, 360),
      'tablet': Size(1024, 1366),
      'desktop': Size(1920, 1080),
    };
    for (final entry in sizes.entries) {
      final game = await pumpPoolAt(tester, entry.value);

      // The fixed-resolution viewport always centers the world, so the
      // canvas center must map to the center of the 1280x720 world —
      // i.e. the middle of the table — at every size.
      final center = entry.value.center(Offset.zero);
      final world = game.camera.globalToLocal(Vector2(center.dx, center.dy));
      expect(world.x, closeTo(640, 0.5), reason: 'x at ${entry.key}');
      expect(world.y, closeTo(360, 0.5), reason: 'y at ${entry.key}');

      // The full rack must be laid out inside the felt at every size.
      expect(game.balls.length, 16, reason: entry.key);
      for (final ball in game.balls) {
        expect(
          PoolGame.feltRect.contains(ball.center.toOffset()),
          isTrue,
          reason: '${ball.type} outside felt at ${entry.key}',
        );
      }
    }
  });

  testWidgets('pool table rotates to fill portrait screens', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // GameWidget is generic (GameWidget<PoolGame>), so match by predicate.
    final gameWidget = find.byWidgetPredicate((w) => w is GameWidget);
    Widget host() =>
        MaterialApp(home: const PoolScreen(playerCount: 2));

    // Portrait window: the game area is rotated a quarter turn.
    tester.view.physicalSize = const Size(600, 800);
    await tester.pumpWidget(host());
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<RotatedBox>(find.byType(RotatedBox)).quarterTurns, 1);
    expect(gameWidget, findsOneWidget);

    // Landscape window: no rotation (the RotatedBox stays mounted with
    // quarterTurns 0, so the game is not remounted on rotation).
    tester.view.physicalSize = const Size(800, 600);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<RotatedBox>(find.byType(RotatedBox)).quarterTurns, 0);
    expect(gameWidget, findsOneWidget);
  });

  test('rack matches the player count: colors, counts, 8-ball', () {
    // 1 player plays the same rack as 2 players.
    final game2 = PoolGame(playerCount: 2);
    game2.rack();
    expect(game2.balls.length, 16); // cue + 15
    expect(game2.balls.where((b) => b.type == BallType.cue).length, 1);
    expect(game2.balls.where((b) => b.type == BallType.red).length, 7);
    expect(game2.balls.where((b) => b.type == BallType.yellow).length, 7);
    expect(game2.balls.where((b) => b.type == BallType.eight).length, 1);

    // 3 players: three equal colors, no 8-ball (14 colored balls would not
    // split evenly three ways).
    final game3 = PoolGame(playerCount: 3);
    game3.rack();
    expect(game3.balls.length, 16); // cue + 15
    expect(game3.balls.where((b) => b.type == BallType.red).length, 5);
    expect(game3.balls.where((b) => b.type == BallType.yellow).length, 5);
    expect(game3.balls.where((b) => b.type == BallType.blue).length, 5);
    expect(game3.balls.where((b) => b.type == BallType.eight).length, 0);

    // 4 players: four colors of four, plus the 8-ball = two extra balls.
    final game4 = PoolGame(playerCount: 4);
    game4.rack();
    expect(game4.balls.length, 18); // cue + 17
    expect(game4.balls.where((b) => b.type == BallType.red).length, 4);
    expect(game4.balls.where((b) => b.type == BallType.yellow).length, 4);
    expect(game4.balls.where((b) => b.type == BallType.blue).length, 4);
    expect(game4.balls.where((b) => b.type == BallType.purple).length, 4);
    expect(game4.balls.where((b) => b.type == BallType.eight).length, 1);
  });

  test('racked balls stay inside the felt for every player count', () {
    for (final playerCount in [1, 2, 3, 4]) {
      final game = PoolGame(playerCount: playerCount);
      game.rack();
      for (final ball in game.balls) {
        expect(
          PoolGame.feltRect.contains(ball.center.toOffset()),
          isTrue,
          reason: '${ball.type} outside felt at $playerCount players',
        );
      }
    }
  });

  /// Keeps only the cue ball plus one parked object ball, so a test shot
  /// can roll out without potting everything (which triggers a rerack).
  void isolateCue(PoolGame game) {
    final cue = game.cueBall!;
    game.balls.removeWhere((b) => b != cue);
    // Two parked object balls, both far off the cue's test path, so test
    // shots never pot the last ball (which would trigger a rerack).
    final parked = [
      (BallType.red, Vector2(1100, 600)),
      (BallType.yellow, Vector2(200, 600)),
    ];
    for (final (type, center) in parked) {
      final ball = Ball(type: type, center: center, radius: PoolGame.ballRadius);
      game.balls.add(ball);
      game.world.add(ball);
    }
  }

  test('pool turn passes to the next player once the balls stop', () {
    final game = PoolGame(playerCount: 3);
    game.rack();
    isolateCue(game);

    expect(game.turnPlayer.value, 1);

    // A shot: cue rolls, then friction stops it — the turn advances.
    game.cueBall!.velocity = Vector2(300, 0);
    for (var i = 0; i < 15 * 60; i++) {
      game.update(1 / 60);
      if (game.turnPlayer.value != 1) break;
    }
    expect(game.turnPlayer.value, 2);

    // ...and keeps rotating, wrapping back to player 1.
    game.cueBall!.velocity = Vector2(300, 0);
    for (var i = 0; i < 15 * 60; i++) {
      game.update(1 / 60);
      if (game.turnPlayer.value != 2) break;
    }
    expect(game.turnPlayer.value, 3);

    game.cueBall!.velocity = Vector2(300, 0);
    for (var i = 0; i < 15 * 60; i++) {
      game.update(1 / 60);
      if (game.turnPlayer.value != 3) break;
    }
    expect(game.turnPlayer.value, 1);

    // A fresh rack resets the turn.
    game.rack();
    expect(game.turnPlayer.value, 1);
  });

  test('sinking a ball keeps the turn; a dry shot passes it', () {
    final game = PoolGame(playerCount: 2);
    game.rack();
    isolateCue(game);

    // Sink the red ball straight into the bottom-right pocket.
    final red = game.balls.firstWhere((b) => b.type == BallType.red);
    red.center = Vector2(1100, 600);
    red.velocity = Vector2(90, 50).normalized() * 400;
    for (var i = 0; i < 15 * 60; i++) {
      game.update(1 / 60);
      if (red.potted) break;
    }
    expect(red.potted, isTrue);
    for (var i = 0; i < 60; i++) {
      game.update(1 / 60); // let the shot fully settle
    }
    expect(game.turnPlayer.value, 1); // sink = shoot again

    // A dry shot passes the turn.
    game.cueBall!.velocity = Vector2(300, 0);
    for (var i = 0; i < 15 * 60; i++) {
      game.update(1 / 60);
      if (game.turnPlayer.value != 1) break;
    }
    expect(game.turnPlayer.value, 2);
  });

  test('head-on ball collision transfers velocity along the normal', () {
    final game = PoolGame(playerCount: 2);
    game.rack();

    // Use the cue ball (racked at the head spot, far from the triangle)
    // and one other ball placed 2.2 radii to its right.
    final a = game.cueBall!;
    final b = game.balls[1];
    a.center = Vector2(PoolGame.headSpot.x, PoolGame.headSpot.y);
    b.center = a.center + Vector2(PoolGame.ballRadius * 2.2, 0);
    a.velocity = Vector2(500, 0);
    b.velocity = Vector2.zero();

    game.update(1 / 60);

    // Momentum is exchanged along x; neither gains y velocity.
    expect(b.velocity.x, greaterThan(0));
    expect(a.velocity.x, lessThan(500));
    expect(a.velocity.y, 0);
    expect(b.velocity.y, 0);
  });

  test('balls slow down and eventually stop from friction alone', () {
    final game = PoolGame(playerCount: 2);
    game.rack();

    final ball = game.balls[0];
    ball.center = Vector2(PoolGame.headSpot.x, PoolGame.footSpot.y);
    ball.velocity = Vector2(800, 0);

    // Simulate 8 seconds.
    for (var i = 0; i < 8 * 60; i++) {
      game.update(1 / 60);
    }
    expect(ball.velocity.length, lessThan(7)); // below the stop threshold
  });

  test('golf course generation places tee and hole far apart', () {
    final game = GolfGame(playerCount: 2, seed: 42);
    game.newCourse();

    final field = GolfGame.fieldRect;
    final minDistance = field.width * 0.5;
    expect((game.tee - game.hole).length, greaterThanOrEqualTo(minDistance));
    expect(field.contains(game.tee.toOffset()), isTrue);
    expect(field.contains(game.hole.toOffset()), isTrue);
  });

  test('golf obstacles never cover the tee, the hole, or each other', () {
    for (final seed in [1, 7, 42, 1234]) {
      final game = GolfGame(playerCount: 2, seed: seed);
      game.newCourse();

      final field = GolfGame.fieldRect;
      expect(game.obstacles.length, lessThanOrEqualTo(6), reason: 'seed $seed');
      for (final obstacle in game.obstacles) {
        final bounds = obstacle.bounds;
        expect(field.contains(bounds.topLeft), isTrue, reason: 'seed $seed');
        expect(field.contains(bounds.bottomRight), isTrue, reason: 'seed $seed');
        final nearTee = bounds.inflate(GolfGame.ballRadius * 6);
        final nearHole = bounds.inflate(GolfGame.holeRadius + GolfGame.ballRadius * 6);
        expect(nearTee.contains(game.tee.toOffset()), isFalse,
            reason: 'seed $seed: obstacle over tee');
        expect(nearHole.contains(game.hole.toOffset()), isFalse,
            reason: 'seed $seed: obstacle over hole');
      }
      for (var i = 0; i < game.obstacles.length; i++) {
        for (var j = i + 1; j < game.obstacles.length; j++) {
          expect(
              game.obstacles[i].bounds.inflate(40).overlaps(game.obstacles[j].bounds),
              isFalse,
              reason: 'seed $seed: obstacles overlap');
        }
      }
    }
  });

  /// Plays [ball] with a gentle shot and steps the game until it stops,
  /// letting the spawn sequence advance.
  void playAndSettle(GolfGame game, GolfBall ball,
      {Vector2? velocity}) {
    game.shoot(ball, (velocity ?? Vector2(120, 0)).clone());
    for (var i = 0; i < 2000 && !ball.velocity.isZero(); i++) {
      game.update(1 / 60);
    }
    game.update(1 / 60);
  }

  test('golf spawns one ball at a time, in player order, at the tee', () {
    final game = GolfGame(playerCount: 4, seed: 5);
    game.newCourse();

    // Only player 1's ball exists at first.
    expect(game.balls.length, 1);
    expect(game.balls.single.player, 1);
    expect(game.balls.single.paint.color.toARGB32(),
        PlayerColors.of(1).toARGB32());
    expect((game.balls.single.center - game.tee).length, closeTo(0, 0.01));

    // Player 2's ball appears only after player 1's ball was shot and
    // stopped, and it also spawns on the tee.
    playAndSettle(game, game.balls.single);
    expect(game.balls.length, 2);
    expect(game.balls[1].player, 2);
    expect(game.balls[1].paint.color.toARGB32(),
        PlayerColors.of(2).toARGB32());
    expect((game.balls[1].center - game.tee).length, closeTo(0, 0.01));

    playAndSettle(game, game.balls[1]);
    playAndSettle(game, game.balls[2]);
    expect(game.balls.length, 4);
    expect(game.balls[3].player, 4);

    // Nobody else is waiting: the last ball spawns nothing further.
    playAndSettle(game, game.balls[3]);
    expect(game.balls.length, 4);
    expect(game.strokes.value, {1: 1, 2: 1, 3: 1, 4: 1});
  });

  test('golf shoot() sets velocity and counts the stroke', () {
    final game = GolfGame(playerCount: 2, seed: 5);
    game.newCourse();

    final ball = game.balls[0];
    game.shoot(ball, Vector2(400, -300));
    expect(ball.velocity, Vector2(400, -300));
    expect(game.strokes.value[1], 1);
    expect(game.strokes.value[2], 0);

    game.shoot(ball, Vector2(100, 0));
    expect(game.strokes.value[1], 2);
  });

  test('slow balls sink into the hole; fast balls roll over it', () {
    final game = GolfGame(playerCount: 2, seed: 5);
    game.newCourse();

    // Get both balls out: play ball 1 so ball 2 spawns too.
    playAndSettle(game, game.balls[0], velocity: Vector2(300, 0));
    expect(game.balls.length, 2);

    // Slow ball sitting on the hole edge.
    final slow = game.balls[0];
    slow.center = game.hole + Vector2(GolfGame.holeRadius - 1, 0);
    slow.velocity = Vector2(50, 0);
    game.update(1 / 60);
    expect(slow.sunk, isTrue);

    // Fast ball flying straight over the cup.
    final fast = game.balls[1];
    fast.center = game.hole + Vector2(GolfGame.holeRadius - 1, 0);
    fast.velocity = Vector2(GolfGame.captureSpeed + 100, 0);
    game.update(1 / 60);
    expect(fast.sunk, isFalse);
    expect(fast.velocity.length, greaterThan(0));
  });

  test('fish tap zones map each lane to a player', () {
    final game = FishGame(playerCount: 3, seed: 1);
    expect(game.playerForTap(Vector2(100, 300)), 1);
    expect(game.playerForTap(Vector2(640, 300)), 2);
    expect(game.playerForTap(Vector2(1200, 300)), 3);
  });

  test('fish flap starts the round and gives upward velocity', () {
    final game = FishGame(playerCount: 2, seed: 1);
    game.newRound();

    expect(game.started.value, isFalse);
    game.flap(1);
    expect(game.started.value, isTrue);
    expect(game.fishes[0].vy, FishGame.flapSpeed);
    expect(game.fishes[1].vy, 0);

    // Gravity pulls the flapped fish down.
    game.update(1 / 60);
    expect(game.fishes[0].vy, greaterThan(FishGame.flapSpeed));
  });

  test('all fish start in the middle of the screen', () {
    final game = FishGame(playerCount: 3, seed: 1);
    game.newRound();
    for (final f in game.fishes) {
      expect(f.worldX, 0);
      expect(game.screenXOf(f.worldX), FishGame.viewportWidth / 2);
      expect((f.center.y - Fish.startY).abs(), lessThanOrEqualTo(60));
    }
  });

  test('seabed and coral hits knock the fish back instead of killing it',
      () {
    final game = FishGame(playerCount: 2, seed: 1);
    game.newRound();
    game.flap(1);

    // Seabed: bounces up and knocks the fish back, but it stays alive.
    game.fishes[0].center = Vector2(
      640,
      FishGame.floorTop - FishGame.fishRadius - 1,
    );
    game.fishes[0].vy = 200;
    game.update(1 / 60);
    expect(game.fishes[0].alive, isTrue);
    expect(game.fishes[0].vy, lessThan(0)); // bounced up

    // Coral: knocked back towards the left edge, still alive.
    game.fishes[0].invuln = 0;
    game.corals.add(CoralPair(game.fishes[0].worldX, 200, 100));
    game.update(1 / 60);
    expect(game.fishes[0].alive, isTrue);
    expect(game.fishes[0].knock, lessThan(0));
    expect(game.roundWinner.value, isNull);
  });

  test('fish pushed off the left edge loses; round resets after a pause',
      () {
    final game = FishGame(playerCount: 2, seed: 1);
    game.newRound();
    game.flap(1);

    // Park fish 1 beyond the left edge (fish 2 leads, so the camera
    // stays put) and let the knockback finish the job.
    game.fishes[1].worldX = 200;
    game.fishes[0].worldX = -670;
    game.fishes[0].knock = -500;
    for (var i = 0; i < 120 && game.fishes[0].alive; i++) {
      game.update(1 / 60);
    }
    expect(game.fishes[0].alive, isFalse);
    expect(game.roundWinner.value, 2);

    // After the round-end timer the round resets with fresh fish.
    for (var i = 0; i < 300 && game.roundWinner.value != null; i++) {
      game.update(1 / 60);
    }
    expect(game.roundWinner.value, isNull);
    expect(game.started.value, isFalse);
    expect(game.fishes.length, 2);
    expect(game.fishes.every((f) => f.alive), isTrue);
  });

  test('the camera keeps the rightmost fish in the middle of the screen',
      () {
    final game = FishGame(playerCount: 3, seed: 1);
    game.newRound();
    game.flap(1);

    // Fish 3 takes the lead; the camera glides over to it.
    game.fishes[2].worldX = 150;
    for (var i = 0; i < 120; i++) {
      game.update(1 / 60);
      game.flap(1);
      game.flap(2);
      game.flap(3);
    }
    final screenX =
        game.fishes[2].worldX - game.cameraX + FishGame.viewportWidth / 2;
    expect(screenX, closeTo(FishGame.viewportWidth / 2, 25));
  });

  test('a bump makes the fish stumble and lose ground', () {
    final game = FishGame(playerCount: 2, seed: 1);
    game.newRound();
    game.flap(1);

    game.fishes[0].knock = -260;
    game.fishes[0].stumble = 1.0;
    final x0 = game.fishes[0].worldX;
    for (var i = 0; i < 60; i++) {
      game.update(1 / 60);
      game.flap(1);
      game.flap(2);
    }
    // The stumbler went backwards while the clean swimmer advanced.
    expect(game.fishes[0].worldX - x0, lessThan(0));
    expect(
      game.fishes[1].worldX,
      greaterThan(game.fishes[0].worldX),
    );
  });

  test('the world slows down while the leader stumbles, others catch up',
      () {
    // Both games: fish 1 leads by 200 px and the camera starts on it.
    final clean = FishGame(playerCount: 2, seed: 1);
    clean.newRound();
    clean.flap(1);
    clean.fishes[0].worldX = 200;
    clean.cameraX = 200;
    for (var i = 0; i < 90; i++) {
      clean.update(1 / 60);
      clean.flap(1);
      clean.flap(2);
    }
    // Clean leader: the camera tracks the full pace, the pack holds.
    expect(clean.cameraX, greaterThan(350));
    expect(
      clean.fishes[0].worldX - clean.fishes[1].worldX,
      greaterThan(150),
    );

    final stumbling = FishGame(playerCount: 2, seed: 1);
    stumbling.newRound();
    stumbling.flap(1);
    stumbling.fishes[0].worldX = 200;
    stumbling.cameraX = 200;
    stumbling.fishes[0].stumble = 1.0;
    for (var i = 0; i < 90; i++) {
      stumbling.update(1 / 60);
      stumbling.flap(1);
      stumbling.flap(2);
    }
    // Stumbling leader: the scene nearly stops and the trailer closes
    // the 200 px gap almost completely.
    expect(stumbling.cameraX, lessThan(clean.cameraX - 50));
    expect(
      stumbling.fishes[0].worldX - stumbling.fishes[1].worldX,
      lessThan(100),
    );
  });

  test('fish trailing the leader get a small rubber-band boost', () {
    final game = FishGame(playerCount: 3, seed: 1);
    game.newRound();
    game.flap(1);

    // Fish 1 is the leader (rightmost; ties go to the first in order).
    game.fishes[1].worldX = -200;
    final leader = game.fishes[0];
    expect(
      game.swimSpeedFor(game.fishes[1], leader),
      FishGame.swimSpeed * (1 + FishGame.catchUpFactor),
    );
    // Level with the leader: plain speed. Stumbling: no swimming at all.
    expect(game.swimSpeedFor(game.fishes[2], leader), FishGame.swimSpeed);
    game.fishes[1].stumble = 1.0;
    expect(game.swimSpeedFor(game.fishes[1], leader), 0);
  });

  test('fish collide with each other', () {
    final game = FishGame(playerCount: 2, seed: 1);
    game.newRound();
    game.flap(1);

    // Overlap fish 2 with fish 1.
    game.fishes[1].worldX = game.fishes[0].worldX + 10;
    game.fishes[1].center = Vector2(
      game.fishes[1].worldX,
      game.fishes[0].center.y,
    );
    game.update(1 / 60);

    // Both take a bump and are pushed apart.
    expect(game.fishes[0].stumble, greaterThan(0));
    expect(game.fishes[1].stumble, greaterThan(0));
    final dx = game.fishes[1].worldX - game.fishes[0].worldX;
    final dy = game.fishes[1].center.y - game.fishes[0].center.y;
    expect(math.sqrt(dx * dx + dy * dy),
        greaterThanOrEqualTo(FishGame.fishRadius * 2 - 0.1));
  });

  test('coral passes score for the players they passed', () {
    final game = FishGame(playerCount: 2, seed: 3);
    game.newRound();
    game.flap(1);

    // A coral spawned left of both fish has been passed by both.
    game.corals.add(CoralPair(-100, 200, 100));
    game.update(1 / 60);
    expect(game.score.value[1], 1);
    expect(game.score.value[2], 1);
  });

  test('obstacle fish bump the fish instead of killing it', () {
    final game = FishGame(playerCount: 2, seed: 3);
    game.newRound();
    game.flap(1);

    game.obstacles.add(ObstacleFish(
      game.fishes[0].worldX,
      game.fishes[0].center.y,
    ));
    game.world.add(game.obstacles.last);
    game.update(1 / 60);
    expect(game.fishes[0].alive, isTrue);
    expect(game.fishes[0].knock, lessThan(0));
  });

  test('corals come in random colours with branch decor', () {
    final game = FishGame(playerCount: 2, seed: 9);
    game.newRound();
    game.flap(1);
    // Rounds reset on their own, so collect colours across frames. Only
    // fish 1 flaps (staying clear of fish 2) so the leader keeps
    // advancing and spawning corals.
    final colors = <Color>{};
    for (var i = 0; i < 900; i++) {
      game.update(1 / 60);
      game.flap(1);
      for (final c in game.corals) {
        expect(FishGame.coralColors.contains(c.color), isTrue,
            reason: 'coral colour not in the palette');
        colors.add(c.color);
      }
    }
    // With several corals spawned over time, more than one colour appears.
    expect(colors.length, greaterThan(1));
  });

  testWidgets('rainbow tile opens the colour picker and applies a colour',
      (tester) async {
    final controller = await _makeController();
    await tester.pumpWidget(MultiPlayerGamesApp(settings: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Player 1'));
    await tester.pumpAndSettle();

    // The preset palette shows; the rainbow tile opens the picker.
    expect(find.text('Use this colour'), findsNothing);
    await tester.tap(find.byIcon(Icons.colorize));
    await tester.pumpAndSettle();
    expect(find.text('Use this colour'), findsOneWidget);

    // Tap the middle of the saturation/value box: a mid-saturation,
    // mid-brightness version of the current hue — not the preset red.
    final box = tester.getRect(find.byKey(const Key('saturation_value_box')));
    await tester.tapAt(box.center);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this colour'));
    await tester.pumpAndSettle();

    final expected = HSVColor.fromColor(const Color(0xFFD93A3A))
        .withSaturation(0.5)
        .withValue(0.5)
        .toColor();
    expect(controller.playerColor(1), expected);
    // Persisted to storage as well.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('playerColor1'), expected.toARGB32());
  });

  test('fish game appears in the registry for 2-4 players only', () {
    final fish = gameRegistry.firstWhere((g) => g.id == 'fish');
    expect(fish.supportsPlayerCount(1), isFalse);
    expect(fish.supportsPlayerCount(2), isTrue);
    expect(fish.supportsPlayerCount(4), isTrue);
    expect(fish.instructions(2), isNot(fish.instructions(4)));
  });
}
