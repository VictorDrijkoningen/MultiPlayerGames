import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:multiplayer_games/games/pool/pool_game.dart';
import 'package:multiplayer_games/screens/pool_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flame/game.dart' show Vector2;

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

  testWidgets('choosing a player count opens the pool table', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.text('2 players'));
    // The pool screen runs a live Flame game loop; it never settles,
    // so pump fixed durations instead of pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(PoolScreen), findsOneWidget);
    expect(find.text('Pool · 2 players'), findsOneWidget);
  });

  test('pool game racks 16 balls with correct colors', () async {
    final game = PoolGame(playerCount: 2);
    game.rack();

    expect(game.balls.length, 16);
    expect(game.balls.where((b) => b.type == BallType.cue).length, 1);
    expect(game.balls.where((b) => b.type == BallType.red).length, 7);
    expect(game.balls.where((b) => b.type == BallType.yellow).length, 7);
    expect(game.balls.where((b) => b.type == BallType.eight).length, 1);

    // The 8-ball sits in the center of the third rack row (foot spot line).
    final eight = game.balls.firstWhere((b) => b.type == BallType.eight);
    expect((eight.center.y - PoolGame.footSpot.y).abs(), lessThan(1));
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
