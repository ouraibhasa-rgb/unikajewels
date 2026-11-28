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

  /// Effective theme: the saved theme plus an optional, unsaved accent
  /// override (album-colour accents).
  WheelTheme get theme {
    final o = _accentOverride;
    if (o == null) return _theme;
    return WheelTheme(id: _theme.id, name: _theme.name, glossy: _theme.glossy, colors: {..._theme.colors, ThemeSlot.accent: o, ThemeSlot.highlight: o});
  }

  /// The saved theme without overrides.
  WheelTheme get baseTheme => _theme;
  Color? _accentOverride;
  Color? get accentOverride => _accentOverride;
  void setAccentOverride(Color? c) {
    if (c == _accentOverride) return;
    _accentOverride = c;
    notifyListeners();
  }
  bool get clicker => _clicker;
  bool get haptics => _haptics;

  /// One level of undo for any theme change (presets, skins, colours).
  bool get canUndo => _prefs.getString(_kPrev) != null;
  static const _kPrev = 'theme.previous.v1';

  bool undo() {
    final raw = _prefs.getString(_kPrev);
    final prev = raw == null ? null : WheelTheme.tryFromJson(jsonDecode(raw));
    if (prev == null) return false;
    _prefs.setString(_kPrev, jsonEncode(_theme.toJson()));
    _theme = prev;
    _prefs.setString(_kTheme, jsonEncode(prev.toJson()));
    notifyListeners();
    return true;
  }

  void apply(WheelTheme t) {
    if (t.id != _theme.id || t.name != _theme.name) _prefs.setString(_kPrev, jsonEncode(_theme.toJson()));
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
