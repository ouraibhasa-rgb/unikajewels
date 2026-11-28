import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'wheel_theme.dart';

/// Holds the active look plus user preferences, persisted across launches.
class ThemeController extends ChangeNotifier {
  ThemeController(this._prefs) {
    final raw = _prefs.getString(_kTheme);
    WheelTheme? saved;
    if (raw != null) {
      try {
        saved = WheelTheme.tryFromJson(jsonDecode(raw));
      } catch (_) {}
    }
    _theme = saved ?? WheelPresets.all.first;
    _clicker = _prefs.getBool(_kClicker) ?? true;
    _haptics = _prefs.getBool(_kHaptics) ?? true;
  }

  static const _kTheme = 'theme.v1';
  static const _kClicker = 'prefs.clicker';
  static const _kHaptics = 'prefs.haptics';

  final SharedPreferences _prefs;
  late WheelTheme _theme;
  late bool _clicker;
  late bool _haptics;

  WheelTheme get theme => _theme;
  bool get clicker => _clicker;
  bool get haptics => _haptics;

  void apply(WheelTheme t) {
    _theme = t;
    _prefs.setString(_kTheme, jsonEncode(t.toJson()));
    notifyListeners();
  }

  void applyById(String id) => apply(WheelPresets.byId(id));

  void setColor(ThemeSlot slot, Color c) => apply(_theme.withColor(slot, c));

  void setGloss(bool g) => apply(_theme.withGloss(g));

  void setClicker(bool v) {
    _clicker = v;
    _prefs.setBool(_kClicker, v);
    notifyListeners();
  }

  void setHaptics(bool v) {
    _haptics = v;
    _prefs.setBool(_kHaptics, v);
    notifyListeners();
  }
}
