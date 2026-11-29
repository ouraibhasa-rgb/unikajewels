import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../player/playback_controller.dart';

enum Appearance { classic, glass, system }

/// 10-foot TV layout: auto = only on devices that report being a TV.
enum TvMode { auto, on, off }

/// Playback indicator ("Visualizer"): off, a small status-bar indicator,
/// or that plus a larger one on Now Playing.
enum IndicatorStyle { off, compact, full }

/// Idle "Return to Now Playing" choices, in seconds (0 = off).
const idleReturnChoices = [0, 15, 30, 60];

/// App-wide preferences that are not part of a colour theme.
/// Every field has a safe default so older installs migrate silently.
class SettingsController extends ChangeNotifier {
  SettingsController(this._prefs) {
    _textScale = (_prefs.getDouble('a11y.textScale') ?? 1.0).clamp(1.0, 2.0);
    _reduceMotion = _prefs.getBool('a11y.reduceMotion') ?? false;
    _reduceTransparency = _prefs.getBool('a11y.reduceTransparency') ?? false;
    _appearance = Appearance.values.firstWhere((a) => a.name == _prefs.getString('ui.appearance'),
        orElse: () => Appearance.classic);
    _expandedLayout = _prefs.getBool('ui.expanded') ?? false;
    _albumAccent = _prefs.getBool('ui.albumAccent') ?? false;
    _lowPower = _prefs.getBool('ui.lowPower') ?? false;
    _privateSession = _prefs.getBool('privacy.privateSession') ?? false;
    _hideTitles = _prefs.getBool('privacy.hideTitles') ?? false;
    _simpleMode = _prefs.getBool('ui.simpleMode') ?? false;
    _indicator = IndicatorStyle.values.firstWhere((m) => m.name == _prefs.getString('ui.indicator'), orElse: () => IndicatorStyle.compact);
    _indicatorArt = _prefs.getBool('ui.indicatorArt') ?? false;
    final idle = _prefs.getInt('ui.idleReturn') ?? 30;
    _idleReturnSec = idleReturnChoices.contains(idle) ? idle : 30;
    _tvMode = TvMode.values.firstWhere((m) => m.name == _prefs.getString('ui.tvMode'), orElse: () => TvMode.auto);
    try {
      _audio = AudioSettings.fromJson(jsonDecode(_prefs.getString('audio.v1') ?? '{}'));
    } catch (_) {
      _audio = const AudioSettings();
    }
  }

  final SharedPreferences _prefs;
  late double _textScale;
  late bool _reduceMotion;
  late bool _reduceTransparency;
  late Appearance _appearance;
  late bool _expandedLayout;
  late bool _albumAccent;
  late bool _lowPower;
  late bool _privateSession;
  late TvMode _tvMode;
  late bool _hideTitles;
  late bool _simpleMode;
  late IndicatorStyle _indicator;
  late bool _indicatorArt;
  late int _idleReturnSec;

  IndicatorStyle get indicator => _indicator;
  void setIndicator(IndicatorStyle v) => _set(() {
        _indicator = v;
        _prefs.setString('ui.indicator', v.name);
      });

  /// Small artwork thumbnail next to the status-bar indicator.
  bool get indicatorArt => _indicatorArt;
  void setIndicatorArt(bool v) => _set(() {
        _indicatorArt = v;
        _prefs.setBool('ui.indicatorArt', v);
      });

  /// Seconds without input before returning to Now Playing (0 = off).
  int get idleReturnSec => _idleReturnSec;
  void setIdleReturnSec(int v) => _set(() {
        _idleReturnSec = idleReturnChoices.contains(v) ? v : 30;
        _prefs.setInt('ui.idleReturn', _idleReturnSec);
      });

  /// Lock screen, notification and widget show "RetroWheel" instead of titles.
  bool get hideTitles => _hideTitles;
  void setHideTitles(bool v) => _set(() {
        _hideTitles = v;
        _prefs.setBool('privacy.hideTitles', v);
      });

  /// Dedicated music-device mode: large, simple main menu.
  bool get simpleMode => _simpleMode;
  void setSimpleMode(bool v) => _set(() {
        _simpleMode = v;
        _prefs.setBool('ui.simpleMode', v);
      });

  /// Set at startup from the platform (Android TV / Google TV).
  bool platformIsTv = false;
  TvMode get tvMode => _tvMode;
  bool get tvLayout => _tvMode == TvMode.on || (_tvMode == TvMode.auto && platformIsTv);
  void setTvMode(TvMode m) => _set(() {
        _tvMode = m;
        _prefs.setString('ui.tvMode', m.name);
      });
  late AudioSettings _audio;

  /// Simple Mode raises text to at least 130 % and turns animations off.
  double get textScale => _simpleMode && _textScale < 1.3 ? 1.3 : _textScale;
  bool get reduceMotion => _reduceMotion || _simpleMode;

  /// The app's own Reduce Motion switch (without Simple Mode).
  bool get userReduceMotion => _reduceMotion;

  /// The system's "Remove animations" / "Reduce motion" setting, as last
  /// reported by the UI (MediaQuery). Not stored.
  bool systemReduceMotion = false;
  bool get reduceTransparency => _reduceTransparency;
  Appearance get appearance => _appearance;
  bool get expandedLayout => _expandedLayout;
  bool get albumAccent => _albumAccent;

  /// Disables blur and heavy effects (manual battery-saver switch; Flutter
  /// exposes no cross-platform battery-saver signal).
  bool get lowPower => _lowPower;

  /// While on, listening events are not recorded.
  bool get privateSession => _privateSession;
  AudioSettings get audio => _audio;

  void _set(void Function() f) {
    f();
    notifyListeners();
  }

  void setTextScale(double v) => _set(() {
        _textScale = v.clamp(1.0, 2.0);
        _prefs.setDouble('a11y.textScale', _textScale);
      });
  void setReduceMotion(bool v) => _set(() {
        _reduceMotion = v;
        _prefs.setBool('a11y.reduceMotion', v);
      });
  void setReduceTransparency(bool v) => _set(() {
        _reduceTransparency = v;
        _prefs.setBool('a11y.reduceTransparency', v);
      });
  void setAppearance(Appearance a) => _set(() {
        _appearance = a;
        _prefs.setString('ui.appearance', a.name);
      });
  void setExpandedLayout(bool v) => _set(() {
        _expandedLayout = v;
        _prefs.setBool('ui.expanded', v);
      });
  void setAlbumAccent(bool v) => _set(() {
        _albumAccent = v;
        _prefs.setBool('ui.albumAccent', v);
      });
  void setLowPower(bool v) => _set(() {
        _lowPower = v;
        _prefs.setBool('ui.lowPower', v);
      });
  void setPrivateSession(bool v) => _set(() {
        _privateSession = v;
        _prefs.setBool('privacy.privateSession', v);
      });
  void setAudio(AudioSettings a) => _set(() {
        _audio = a;
        _prefs.setString('audio.v1', jsonEncode(a.toJson()));
      });

  /// Resolved glass usage: user choice, system accessibility, power.
  bool useGlass({required bool systemHighContrast, required bool systemReduceMotion}) {
    if (_reduceTransparency || _lowPower || systemHighContrast) return false;
    switch (_appearance) {
      case Appearance.classic:
        return false;
      case Appearance.glass:
        return true;
      case Appearance.system:
        // "Follow system": glass unless the OS asks for less motion/effects.
        return !systemReduceMotion;
    }
  }

  // Generic small string/bool storage for feature modules.
  SharedPreferences get prefs => _prefs;
}
