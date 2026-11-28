import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../player/playback_controller.dart';
import 'dsp.dart';

/// Music Presets state: one active preset (never stacked), an optional
/// unsaved edit of it, personal presets, bypass for comparison and the
/// global / per-output choice. Free and fully offline.
class SoundPresets extends ChangeNotifier {
  SoundPresets(this._prefs, this.playback, {DspCaps? caps, String? Function()? outputName})
      : caps = caps ?? DspCaps.forPlatform(_platformName()),
        _outputName = outputName {
    _load();
    _push();
    playback.addListener(outputChanged);
  }

  static String _platformName() {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      _ => 'unknown',
    };
  }

  static const _k = 'presets.v1';
  final SharedPreferences _prefs;
  final PlaybackController playback;
  final DspCaps caps;
  final String? Function()? _outputName;

  final List<SoundPreset> personal = [];
  String _activeId = 'flat';
  SoundPreset? _edit; // unsaved changes to the active preset
  bool _bypass = false;
  bool levelMatch = true;
  bool _perOutput = false;
  final Map<String, String> _outputPresets = {};

  bool get bypass => _bypass;
  bool get perOutput => _perOutput;
  bool get edited => _edit != null;

  /// Output name when the engine reports a real device (not "auto").
  String? get outputName {
    final n = _outputName?.call();
    return n == null || n.isEmpty || n == 'auto' ? null : n;
  }

  bool get perOutputAvailable => outputName != null;

  List<SoundPreset> get all => [...factoryPresets, ...personal];
  SoundPreset byId(String id) => all.where((p) => p.id == id).firstOrNull ?? factoryPresets.first;

  /// The saved preset that is selected.
  SoundPreset get selected => byId(_activeId);

  /// What is being heard (selected preset plus unsaved edits).
  SoundPreset get current => _edit ?? selected;

  /// Why a preset cannot run here, or null.
  String? unavailableReason(SoundPreset p) {
    if (!caps.eq) return caps.note;
    if (p.needsSpatial && !caps.spatial) {
      return '${p.name} needs a spatial (echo) effect that this device\'s audio engine does not include. It is not replaced by an EQ-only imitation.';
    }
    return null;
  }

  double get headroomDb => autoHeadroomDb(current);

  // ------------------------------------------------------------ persistence
  void _load() {
    try {
      final j = jsonDecode(_prefs.getString(_k) ?? 'null');
      if (j is Map) {
        for (final raw in (j['personal'] as List? ?? const [])) {
          try {
            personal.add(SoundPreset.import(jsonEncode(raw['preset']), id: '${raw['id']}'));
          } catch (_) {}
        }
        _activeId = '${j['active'] ?? 'flat'}';
        _bypass = j['bypass'] == true;
        levelMatch = j['levelMatch'] != false;
        _perOutput = j['perOutput'] == true;
        (j['outputs'] as Map? ?? const {}).forEach((k, v) => _outputPresets['$k'] = '$v');
        if (j['edit'] != null) {
          try {
            _edit = SoundPreset.import(jsonEncode(j['edit']), id: _activeId).copyWith(category: selected.category, name: selected.name);
          } catch (_) {}
        }
      } else {
        _migrateLegacy();
      }
    } catch (_) {}
    if (!all.any((p) => p.id == _activeId)) _activeId = 'flat';
  }

  /// 1.0/1.1 stored a simple EQ name in the audio settings.
  void _migrateLegacy() {
    final old = playback.audio.eq;
    final raw = _prefs.getString('audio.v1');
    String? legacy = old;
    if (raw != null) {
      try {
        legacy = (jsonDecode(raw) as Map)['eq'] as String? ?? old;
      } catch (_) {}
    }
    final id = migrateLegacyEq(legacy ?? 'flat');
    if (id == 'legacy_loudness') personal.add(legacyLoudness());
    _activeId = id ?? 'flat';
    _save();
  }

  void _save() {
    _prefs.setString(
        _k,
        jsonEncode({
          'v': 1,
          'personal': [for (final p in personal) {'id': p.id, 'preset': p.toJson()}],
          'active': _activeId,
          if (_edit != null) 'edit': _edit!.toJson(),
          'bypass': _bypass,
          'levelMatch': levelMatch,
          'perOutput': _perOutput,
          'outputs': _outputPresets,
        }));
  }

  // ------------------------------------------------------------- engine
  /// What the engine receives. Bypass keeps the same filters at 0 dB so
  /// switching is instant; with level matching it keeps the headroom
  /// reduction too, so the comparison is not biased by loudness.
  DspGraph graph() {
    final p = current;
    final ok = unavailableReason(p) == null;
    final effective = ok ? p : factoryPresets.first;
    final head = autoHeadroomDb(effective);
    if (_bypass) {
      return DspGraph(bandGains: List.filled(eqFrequencies.length, 0), preampDb: levelMatch ? effective.preampDb + head : 0,
          spatial: null, limiter: caps.limiter, enabled: caps.eq);
    }
    return DspGraph(
      bandGains: effective.bands,
      preampDb: effective.preampDb + head,
      spatial: caps.spatial ? effective.spatial : null,
      limiter: caps.limiter,
      enabled: caps.eq,
    );
  }

  void _push() {
    playback.setDsp(caps.eq ? graph() : null);
    notifyListeners();
  }

  // ------------------------------------------------------------- actions
  /// Selects a preset (replacing the previous one — presets never stack)
  /// and discards unsaved edits. Returns an error message or null.
  String? select(String id) {
    final p = byId(id);
    final why = unavailableReason(p);
    if (why != null) return why;
    _activeId = p.id;
    _edit = null;
    if (_perOutput && outputName != null) _outputPresets[outputName!] = p.id;
    _save();
    _push();
    return null;
  }

  void setBypass(bool on) {
    _bypass = on;
    _save();
    _push();
  }

  void setLevelMatch(bool on) {
    levelMatch = on;
    _save();
    _push();
  }

  /// Explicit choice: one setting for all outputs, or per output where the
  /// engine reports which output is in use.
  String? setPerOutput(bool on) {
    if (on && !perOutputAvailable) return 'This device does not report which headphones or speakers are in use, so one setting applies to all outputs.';
    _perOutput = on;
    if (on) _outputPresets[outputName!] = _activeId;
    _save();
    notifyListeners();
    return null;
  }

  /// Call when the output changes; switches only if the user chose
  /// per-output settings and saved one for this output.
  void outputChanged() {
    final n = outputName;
    if (!_perOutput || n == null) return;
    final id = _outputPresets[n];
    if (id != null && id != _activeId) select(id);
  }

  void setBand(int i, double db) {
    _edit = current.withBand(i, db);
    _afterEdit();
  }

  void setPreamp(double db) {
    _edit = current.copyWith(preampDb: (db.clamp(preampMinDb, preampMaxDb) * 10).roundToDouble() / 10);
    _afterEdit();
  }

  String? setSpatial(Spatial? s) {
    if (s != null && !caps.spatial) return 'Spatial effects are not available on this device.';
    _edit = current.copyWith(spatial: s, clearSpatial: s == null);
    _afterEdit();
    return null;
  }

  void _afterEdit() {
    if (_edit != null && _edit!.sameSoundAs(selected)) _edit = null;
    _save();
    _push();
  }

  /// Undo unsaved changes.
  void resetEdits() {
    _edit = null;
    _save();
    _push();
  }

  String _newId() => 'my_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random().nextInt(999)}';

  String uniqueName(String base) {
    var name = base.trim().isEmpty ? 'My Preset' : base.trim();
    if (name.length > 40) name = name.substring(0, 40);
    final taken = all.map((p) => p.name.toLowerCase()).toSet();
    if (!taken.contains(name.toLowerCase())) return name;
    for (var i = 2;; i++) {
      final n = '$name ($i)';
      if (!taken.contains(n.toLowerCase())) return n;
    }
  }

  /// Saves what you hear as a new personal preset (factory presets are
  /// never changed) and selects it.
  SoundPreset saveAsNew(String name) {
    final p = current.copyWith(id: _newId(), name: uniqueName(name), category: PresetCategory.personal, note: '');
    personal.add(p);
    _activeId = p.id;
    _edit = null;
    _save();
    _push();
    return p;
  }

  /// Overwrites a personal preset with the current edits.
  String? saveEdits() {
    if (_edit == null) return 'No changes to save';
    if (selected.isFactory) return 'Factory presets stay unchanged. Use Save as New Preset.';
    final i = personal.indexWhere((p) => p.id == _activeId);
    personal[i] = _edit!.copyWith(id: selected.id, name: selected.name, category: PresetCategory.personal);
    _edit = null;
    _save();
    _push();
    return null;
  }

  SoundPreset duplicate(String id) {
    final src = byId(id);
    final p = src.copyWith(id: _newId(), name: uniqueName('${src.name} copy'), category: PresetCategory.personal);
    personal.add(p);
    _save();
    notifyListeners();
    return p;
  }

  String? rename(String id, String name) {
    final i = personal.indexWhere((p) => p.id == id);
    if (i < 0) return 'Factory presets cannot be renamed';
    personal[i] = personal[i].copyWith(name: uniqueName(name));
    _save();
    notifyListeners();
    return null;
  }

  void delete(String id) {
    personal.removeWhere((p) => p.id == id);
    _outputPresets.removeWhere((_, v) => v == id);
    if (_activeId == id) {
      _activeId = 'flat';
      _edit = null;
      _push();
    }
    _save();
    notifyListeners();
  }

  /// Validated import; returns the new preset or throws [PresetFormatError].
  SoundPreset importText(String text) {
    final p = SoundPreset.import(text, id: _newId());
    final named = p.copyWith(name: uniqueName(p.name));
    personal.add(named);
    _save();
    notifyListeners();
    return named;
  }

  // ------------------------------------------------------- linked devices
  /// Shared with controllers through Link & Play: the receiver's real
  /// capabilities and what it confirmed it is applying.
  Map<String, Object?> describe() => {
        'preset': current.name,
        'presetId': _activeId,
        'edited': edited,
        'bypass': _bypass,
        'headroomDb': headroomDb,
        'caps': caps.toJson(),
        'available': [for (final p in factoryPresets) if (unavailableReason(p) == null) p.id],
      };
}
