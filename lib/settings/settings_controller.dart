import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  bool _sound = true;
  bool _haptics = true;

  bool get sound => _sound;
  bool get haptics => _haptics;

  /// Reads stored values, falling back to defaults for missing keys.
  Future<void> load() async {
    _sound = _prefs.getBool(_keySound) ?? _sound;
    _haptics = _prefs.getBool(_keyHaptics) ?? _haptics;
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
}
