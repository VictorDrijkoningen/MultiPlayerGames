import 'dart:ui';

/// The color of each player, shared across every game in the app
/// (pool rack colors, golf balls, score displays, ...).
///
/// The palette can be changed in the settings screen: the settings
/// controller persists the values and pushes them here via [apply].
abstract final class PlayerColors {
  /// The default palette (also used as fallback for missing settings).
  static const List<Color> defaults = [
    Color(0xFFD93A3A), // player 1: red
    Color(0xFFF2C94C), // player 2: yellow
    Color(0xFF3A6FD8), // player 3: blue
    Color(0xFF9B59D0), // player 4: purple
  ];

  static List<Color> all = List.of(defaults);

  static Color get red => all[0];
  static Color get yellow => all[1];
  static Color get blue => all[2];
  static Color get purple => all[3];

  /// Color of player [n], 1-based.
  static Color of(int n) => all[n - 1];

  /// Replaces the whole palette (called by the settings controller).
  static void apply(List<Color> colors) => all = List.of(colors);
}
