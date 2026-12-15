import 'package:flutter_test/flutter_test.dart';

import 'package:multiplayer_games/main.dart';
import 'package:multiplayer_games/screens/main_menu_screen.dart';

void main() {
  testWidgets('main menu shows player count options and settings', (tester) async {
    await tester.pumpWidget(const MultiPlayerGamesApp());

    expect(find.text('MultiPlayerGames'), findsOneWidget);
    expect(find.text('1 player'), findsOneWidget);
    expect(find.text('2 players'), findsOneWidget);
    expect(find.text('3 players'), findsOneWidget);
    expect(find.text('4 players'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('tapping a player count opens the placeholder game screen', (tester) async {
    await tester.pumpWidget(const MultiPlayerGamesApp());

    await tester.tap(find.text('2 players'));
    await tester.pumpAndSettle();

    expect(find.text('2-player game'), findsOneWidget);
  });

  testWidgets('background falls back to gradient when asset is missing', (tester) async {
    await tester.pumpWidget(const MultiPlayerGamesApp());

    // errorBuilder in MainMenuScreen substitutes a gradient for the
    // not-yet-generated dummy image; the menu must still render.
    expect(find.byType(MainMenuScreen), findsOneWidget);
    expect(find.text('How many players on this device?'), findsOneWidget);
  });
}
