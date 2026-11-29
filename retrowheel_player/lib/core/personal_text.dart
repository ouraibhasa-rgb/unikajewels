import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:shared_preferences/shared_preferences.dart';

/// The four personal text fields (Themes › Personal Text).
enum PersonalField {
  nickname('Nickname', 24, 'Shown in the welcome message and About'),
  welcome('Welcome Message', 60, 'Shown briefly when the app opens'),
  header('Display Header', 20, 'Replaces the name at the top of the main menu'),
  signature('Signature', 40, 'Shown in About and when nothing is playing');

  const PersonalField(this.label, this.maxLength, this.help);
  final String label;
  final int maxLength;
  final String help;
}

/// User-written decoration. Stored only on this device, always rendered as
/// plain text, never used in place of song/book metadata, status text or
/// accessibility labels.
class PersonalText extends ChangeNotifier {
  PersonalText(this._prefs);
  final SharedPreferences _prefs;

  static String _key(PersonalField f) => 'personal.${f.name}';

  String operator [](PersonalField f) => _prefs.getString(_key(f)) ?? '';

  void set(PersonalField f, String raw) {
    final v = sanitize(raw, f.maxLength);
    v.isEmpty ? _prefs.remove(_key(f)) : _prefs.setString(_key(f), v);
    notifyListeners();
  }

  void reset() {
    for (final f in PersonalField.values) {
      _prefs.remove(_key(f));
    }
    notifyListeners();
  }

  bool get isEmpty => PersonalField.values.every((f) => this[f].isEmpty);

  /// The welcome line to show at launch, or null.
  String? get welcomeLine {
    final w = this[PersonalField.welcome];
    if (w.isNotEmpty) return w;
    final n = this[PersonalField.nickname];
    return n.isEmpty ? null : 'Welcome back, $n';
  }

  /// Plain single-line text: control characters and bidi overrides or
  /// isolates are removed (they could reorder or hide surrounding text),
  /// whitespace and line breaks become single spaces, and the length is
  /// limited in user-perceived characters so emoji and combining marks
  /// are never cut in half. Letters of any script are kept.
  static String sanitize(String raw, int maxLength) {
    final buf = StringBuffer();
    for (final r in raw.runes) {
      final isControl = r < 0x20 || (r >= 0x7f && r < 0xa0);
      final isBidi = (r >= 0x202a && r <= 0x202e) || (r >= 0x2066 && r <= 0x2069) || r == 0x200e || r == 0x200f || r == 0x061c;
      final isOther = r == 0xfeff || r == 0x2028 || r == 0x2029 || (r >= 0xfff9 && r <= 0xfffb);
      if (r == 0x09 || r == 0x0a || r == 0x0d || r == 0x2028 || r == 0x2029) {
        buf.write(' ');
      } else if (!isControl && !isBidi && !isOther) {
        buf.writeCharCode(r);
      }
    }
    final s = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    final chars = s.characters;
    return chars.length <= maxLength ? s : chars.take(maxLength).toString().trimRight();
  }
}
