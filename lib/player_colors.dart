import 'dart:ui';

/// The color of each player, shared across every game in the app
/// (pool rack colors, golf balls, score displays, ...).
abstract final class PlayerColors {
  static const red = Color(0xFFD93A3A); // player 1
  static const yellow = Color(0xFFF2C94C); // player 2
  static const blue = Color(0xFF3A6FD8); // player 3
  static const purple = Color(0xFF9B59D0); // player 4

  static const List<Color> all = [red, yellow, blue, purple];

  /// Color of player [n], 1-based.
  static Color of(int n) => all[n - 1];
}
