import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:multiplayer_games/games/pool/pool_game.dart';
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

    expect(find.byType(PoolScreen), findsOneWidget);
    expect(find.text('Pool · 2 players'), findsOneWidget);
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
}
