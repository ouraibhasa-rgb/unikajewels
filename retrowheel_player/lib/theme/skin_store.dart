import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'skin_import.dart';
import 'wheel_theme.dart';

/// Imported skins are stored as derived colour themes only (the original
/// archive is not kept), so nothing from a skin file lingers on disk.
class SkinStore extends ChangeNotifier {
  SkinStore(this._prefs) {
    try {
      for (final j in (jsonDecode(_prefs.getString(_k) ?? '[]') as List).cast<Map>()) {
        final t = WheelTheme.tryFromJson(j['theme']);
        if (t != null) _skins.add((theme: t, notes: ((j['notes'] as List?) ?? const []).whereType<String>().toList()));
      }
    } catch (_) {}
  }

  static const _k = 'skins.v1';
  static const maxSkins = 20;
  final SharedPreferences _prefs;
  final List<({WheelTheme theme, List<String> notes})> _skins = [];
  List<({WheelTheme theme, List<String> notes})> get skins => List.unmodifiable(_skins);

  static List<String> notesOf(SkinReport r) => [
        for (final (what, s, note) in r.items) '$what: ${s.name} — $note',
        ...r.warnings,
      ];

  String save(ImportedSkin s) {
    var name = s.name;
    var i = 2;
    while (_skins.any((x) => x.theme.name == name)) {
      name = '${s.name} ($i)';
      i++;
    }
    if (_skins.length >= maxSkins) return 'You can keep up to $maxSkins skins. Delete one first.';
    final t = WheelTheme(id: 'skin', name: name, colors: s.theme.colors, glossy: s.theme.glossy);
    _skins.add((theme: t, notes: notesOf(s.report)));
    _persist();
    return 'Saved "$name"';
  }

  void delete(String name) {
    _skins.removeWhere((x) => x.theme.name == name);
    _persist();
  }

  void _persist() {
    _prefs.setString(_k, jsonEncode([for (final s in _skins) {'theme': s.theme.toJson(), 'notes': s.notes}]));
    notifyListeners();
  }
}
