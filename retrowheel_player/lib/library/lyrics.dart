/// Parsed lyrics: either timed (LRC) or plain text.
class Lyrics {
  const Lyrics({required this.lines, required this.timed, this.source = ''});

  final List<LyricLine> lines;
  final bool timed;

  /// Where they came from (sidecar file, embedded tag, imported).
  final String source;

  bool get isEmpty => lines.isEmpty;

  /// Index of the line active at [pos] (timed lyrics), or -1.
  int activeIndex(Duration pos) {
    if (!timed || lines.isEmpty) return -1;
    var lo = 0, hi = lines.length - 1, ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (lines[mid].time! <= pos) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }

  /// Parses LRC (with `[mm:ss.xx]` stamps, multiple stamps per line and an
  /// optional `[offset:+/-ms]` tag) or falls back to plain text. Input is
  /// untrusted file content: length-capped and never interpreted as
  /// anything but display text.
  static Lyrics parse(String raw, {String source = ''}) {
    if (raw.length > 256 * 1024) raw = raw.substring(0, 256 * 1024);
    final stamp = RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
    final offsetTag = RegExp(r'^\[offset:\s*([+-]?\d+)\s*\]', caseSensitive: false);
    final metaTag = RegExp(r'^\[(ar|ti|al|by|length|re|ve|au|#):', caseSensitive: false);
    var offsetMs = 0;
    final timed = <LyricLine>[];
    final plain = <LyricLine>[];
    for (final line in raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n')) {
      final trimmed = line.trim();
      final off = offsetTag.firstMatch(trimmed);
      if (off != null) {
        offsetMs = int.tryParse(off.group(1)!) ?? 0;
        continue;
      }
      if (metaTag.hasMatch(trimmed)) continue;
      final stamps = stamp.allMatches(trimmed).toList();
      if (stamps.isNotEmpty && stamps.first.start == 0) {
        final text = trimmed.substring(stamps.last.end).trim();
        for (final m in stamps) {
          final min = int.parse(m.group(1)!);
          final sec = int.parse(m.group(2)!);
          final fracStr = m.group(3) ?? '0';
          final frac = int.parse(fracStr) * (fracStr.length == 1 ? 100 : fracStr.length == 2 ? 10 : 1);
          // LRC offset: positive values make lyrics appear sooner.
          var ms = (min * 60 + sec) * 1000 + frac - offsetMs;
          if (ms < 0) ms = 0;
          timed.add(LyricLine(text, Duration(milliseconds: ms)));
        }
      } else {
        plain.add(LyricLine(trimmed, null));
      }
    }
    if (timed.isNotEmpty) {
      timed.sort((a, b) => a.time!.compareTo(b.time!));
      return Lyrics(lines: timed, timed: true, source: source);
    }
    // Trim leading/trailing blank lines for plain lyrics.
    while (plain.isNotEmpty && plain.first.text.isEmpty) {
      plain.removeAt(0);
    }
    while (plain.isNotEmpty && plain.last.text.isEmpty) {
      plain.removeLast();
    }
    return Lyrics(lines: plain, timed: false, source: source);
  }
}

class LyricLine {
  const LyricLine(this.text, this.time);
  final String text;
  final Duration? time;
}
