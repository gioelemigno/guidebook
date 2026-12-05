import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TextSize {
  small(0.9),
  medium(1.0),
  large(1.15);

  const TextSize(this.scale);
  final double scale;
  String get label => name[0].toUpperCase() + name.substring(1);
}

/// App settings (board `AppSettings`): only the text size is a real choice;
/// the theme is dark only.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs) : _size = _read(_prefs);
  final SharedPreferences _prefs;
  TextSize _size;

  static const _k = 'settings.textSize';

  static TextSize _read(SharedPreferences p) =>
      TextSize.values.where((e) => e.name == p.getString(_k)).firstOrNull ?? TextSize.medium;

  TextSize get textSize => _size;

  Future<void> setTextSize(TextSize s) async {
    _size = s;
    notifyListeners();
    await _prefs.setString(_k, s.name);
  }
}
