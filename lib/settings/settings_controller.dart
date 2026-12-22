import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../player_colors.dart';

/// App-wide settings, persisted as key/value pairs via shared_preferences.
///
/// Created once in main() (after loading stored values), exposed to the
/// widget tree through [SettingsScope], and listened to by screens that
/// display settings. Every mutation is written to storage immediately and
/// then notifies listeners.
class SettingsController extends ChangeNotifier {
  SettingsController(this._prefs);

  final SharedPreferences _prefs;

  static const _keySound = 'sound';
  static const _keyHaptics = 'haptics';
  static const _playerColorKey = 'playerColor'; // + player number

  static const playerCount = 4;

  bool _sound = true;
  bool _haptics = true;
  List<Color> _playerColors = List.of(PlayerColors.defaults);

  bool get sound => _sound;
  bool get haptics => _haptics;

  /// The (unmodifiable) palette of player colors, index 0 = player 1.
  List<Color> get playerColors => List.unmodifiable(_playerColors);

  /// Color of [player], 1-based.
  Color playerColor(int player) => _playerColors[player - 1];

  /// Reads stored values, falling back to defaults for missing keys.
  Future<void> load() async {
    _sound = _prefs.getBool(_keySound) ?? _sound;
    _haptics = _prefs.getBool(_keyHaptics) ?? _haptics;
    _playerColors = List.of(PlayerColors.defaults);
    for (var p = 1; p <= playerCount; p++) {
      final stored = _prefs.getInt('$_playerColorKey$p');
      if (stored != null) _playerColors[p - 1] = Color(stored);
    }
    PlayerColors.apply(_playerColors);
    notifyListeners();
  }

  Future<void> setSound(bool value) async {
    if (value == _sound) return;
    _sound = value;
    await _prefs.setBool(_keySound, value);
    notifyListeners();
  }

  Future<void> setHaptics(bool value) async {
    if (value == _haptics) return;
    _haptics = value;
    await _prefs.setBool(_keyHaptics, value);
    notifyListeners();
  }

  /// Sets the color of [player] (1-based), persists it, and pushes the
  /// palette to [PlayerColors] so every game picks it up.
  Future<void> setPlayerColor(int player, Color color) async {
    if (player < 1 || player > playerCount) return;
    if (_playerColors[player - 1] == color) return;
    _playerColors[player - 1] = color;
    await _prefs.setInt('$_playerColorKey$player', color.toARGB32());
    PlayerColors.apply(_playerColors);
    notifyListeners();
  }
}
