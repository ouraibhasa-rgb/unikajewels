import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show Inflate, OutputMemoryStream;
import 'package:material_ui/material_ui.dart';

import '../ui/glass.dart' show contrast;
import 'wheel_theme.dart';

/// Imports the *colours* of a classic Winamp skin (.wsz) into a RetroWheel
/// theme. RetroWheel's layout is its own, so skin bitmaps are not drawn
/// pixel-for-pixel; colours are read from pledit.txt, viscolor.txt and
/// main.bmp. Nothing in a skin is ever executed.
///
/// Compatibility (also shown in the app):
/// * pledit.txt list colours — supported
/// * main.bmp body colour — supported (uncompressed 8/24/32-bit BMP)
/// * viscolor.txt accent — supported
/// * button/slider bitmaps, region.txt shapes, cursors, fonts — unsupported
/// * modern skins (.wal, XML + MAKI scripts) — unsupported, refused
class SkinLimits {
  static const maxArchiveBytes = 10 * 1024 * 1024;
  static const maxEntries = 200;
  static const maxEntryBytes = 8 * 1024 * 1024;
  static const maxTotalBytes = 40 * 1024 * 1024;
  static const maxRatio = 200; // uncompressed / compressed per entry
  static const maxImageSide = 2048;
}

const _executable = {
  'exe', 'dll', 'scr', 'bat', 'cmd', 'com', 'vbs', 'js', 'jse', 'ps1', 'sh', 'jar', 'maki', 'so', 'dylib', 'msi', 'lnk', 'wsf', 'hta', 'py'
};

class SkinError implements Exception {
  SkinError(this.message);
  final String message;
  @override
  String toString() => message;
}

enum Support { supported, partial, experimental, unsupported }

class SkinReport {
  final List<(String, Support, String)> items = [];
  final List<String> warnings = [];
  void add(String what, Support s, String note) => items.add((what, s, note));
}

class ImportedSkin {
  ImportedSkin(this.name, this.theme, this.report);
  final String name;
  final WheelTheme theme;
  final SkinReport report;
}

class _Entry {
  _Entry(this.name, this.method, this.compressed, this.size, this.offset);
  final String name;
  final int method, compressed, size, offset;
}

/// Output that refuses to grow past [cap] (stops zip bombs that lie about
/// their size).
class _CappedOutput extends OutputMemoryStream {
  _CappedOutput(this.cap);
  final int cap;
  @override
  void writeByte(int value) {
    if (length + 1 > cap) throw SkinError('A file in the skin is larger than it claims (possible zip bomb)');
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    if (this.length + (length ?? bytes.length) > cap) throw SkinError('A file in the skin is larger than it claims (possible zip bomb)');
    super.writeBytes(bytes, length: length);
  }
}

int _u16(Uint8List b, int o) => b[o] | b[o + 1] << 8;
int _u32(Uint8List b, int o) => b[o] | b[o + 1] << 8 | b[o + 2] << 16 | b[o + 3] << 24;

/// Reads the central directory with strict validation. No file is written.
List<_Entry> _listZip(Uint8List b) {
  if (b.length < 22) throw SkinError('Not a skin file (too small)');
  var eocd = -1;
  for (var i = b.length - 22; i >= 0 && i >= b.length - 22 - 65535; i--) {
    if (_u32(b, i) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw SkinError('Not a valid .wsz (zip) file');
  final count = _u16(b, eocd + 10);
  final cdSize = _u32(b, eocd + 12);
  final cdOff = _u32(b, eocd + 16);
  if (count > SkinLimits.maxEntries) throw SkinError('Too many files in the skin ($count)');
  if (cdOff + cdSize > b.length) throw SkinError('Damaged skin file');
  final out = <_Entry>[];
  var p = cdOff;
  var total = 0;
  for (var i = 0; i < count; i++) {
    if (p + 46 > b.length || _u32(b, p) != 0x02014b50) throw SkinError('Damaged skin file');
    final flags = _u16(b, p + 8);
    final method = _u16(b, p + 10);
    final comp = _u32(b, p + 20), size = _u32(b, p + 24);
    final nl = _u16(b, p + 28), el = _u16(b, p + 30), cl = _u16(b, p + 32);
    final off = _u32(b, p + 42);
    if (p + 46 + nl > b.length) throw SkinError('Damaged skin file');
    final name = utf8.decode(b.sublist(p + 46, p + 46 + nl), allowMalformed: true);
    p += 46 + nl + el + cl;
    if (flags & 1 != 0) throw SkinError('Encrypted skins are not supported');
    final norm = name.replaceAll('\\', '/');
    if (norm.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(norm) || norm.split('/').contains('..') || norm.contains('\u0000')) {
      throw SkinError('Unsafe file path in skin: $name');
    }
    if (norm.endsWith('/')) continue; // directory
    final ext = norm.contains('.') ? norm.split('.').last.toLowerCase() : '';
    if (_executable.contains(ext)) throw SkinError('This skin contains a program or script ($name). RetroWheel never runs code from skins, so it was refused.');
    if (size > SkinLimits.maxEntryBytes) throw SkinError('$name is too large');
    if (comp > 0 && size / comp > SkinLimits.maxRatio) throw SkinError('$name is suspiciously compressed (possible zip bomb)');
    total += size;
    if (total > SkinLimits.maxTotalBytes) throw SkinError('Skin is too large when unpacked');
    if (method != 0 && method != 8) throw SkinError('Unsupported compression in $name');
    out.add(_Entry(norm, method, comp, size, off));
  }
  return out;
}

Uint8List _read(Uint8List b, _Entry e) {
  if (e.offset + 30 > b.length || _u32(b, e.offset) != 0x04034b50) throw SkinError('Damaged skin file');
  final start = e.offset + 30 + _u16(b, e.offset + 26) + _u16(b, e.offset + 28);
  if (start + e.compressed > b.length) throw SkinError('Damaged skin file');
  final raw = Uint8List.sublistView(b, start, start + e.compressed);
  if (e.method == 0) {
    if (e.compressed != e.size) throw SkinError('Damaged skin file');
    return Uint8List.fromList(raw);
  }
  final out = _CappedOutput(e.size);
  try {
    Inflate(raw, output: out);
  } on SkinError {
    rethrow;
  } catch (_) {
    throw SkinError('Damaged data in ${e.name}');
  }
  final bytes = out.getBytes();
  if (bytes.length != e.size) throw SkinError('Damaged data in ${e.name}');
  return bytes;
}

Color? _hex(String? v) {
  if (v == null) return null;
  final m = RegExp(r'#?([0-9a-fA-F]{6})').firstMatch(v.trim());
  return m == null ? null : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

/// BMP header check plus an average colour of the centre area (sampled).
({int w, int h, Color? avg}) _bmp(Uint8List b, String name) {
  if (b.length < 54 || b[0] != 0x42 || b[1] != 0x4D) throw SkinError('$name is not a valid bitmap');
  final w = _u32(b, 18).toSigned(32), hRaw = _u32(b, 22).toSigned(32), h = hRaw.abs();
  if (w <= 0 || h <= 0 || w > SkinLimits.maxImageSide || h > SkinLimits.maxImageSide) throw SkinError('$name has unsupported dimensions (${w}x$h)');
  final bpp = _u16(b, 28), compression = _u32(b, 30), dataOff = _u32(b, 10), headerSize = _u32(b, 14);
  if (compression != 0 || !(bpp == 8 || bpp == 24 || bpp == 32)) return (w: w, h: h, avg: null);
  final stride = ((w * bpp + 31) ~/ 32) * 4;
  if (dataOff + stride * h > b.length) throw SkinError('$name is truncated');
  final palOff = 14 + headerSize;
  var r = 0, g = 0, bl = 0, n = 0;
  for (var y = h ~/ 4; y < h * 3 ~/ 4; y += (h ~/ 16).clamp(1, h)) {
    for (var x = w ~/ 4; x < w * 3 ~/ 4; x += (w ~/ 16).clamp(1, w)) {
      final o = dataOff + y * stride;
      int pr, pg, pb;
      if (bpp == 8) {
        final idx = b[o + x];
        final po = palOff + idx * 4;
        if (po + 2 >= b.length) continue;
        pb = b[po];
        pg = b[po + 1];
        pr = b[po + 2];
      } else {
        final px = o + x * (bpp ~/ 8);
        pb = b[px];
        pg = b[px + 1];
        pr = b[px + 2];
      }
      r += pr;
      g += pg;
      bl += pb;
      n++;
    }
  }
  return (w: w, h: h, avg: n == 0 ? null : Color.fromARGB(255, r ~/ n, g ~/ n, bl ~/ n));
}

Color _readable(Color text, Color bg, SkinReport rep, String what) {
  if (contrast(text, bg) >= 4.5) return text;
  final fixed = [Colors.white, Colors.black].reduce((a, b) => contrast(a, bg) >= contrast(b, bg) ? a : b);
  rep.warnings.add('$what was hard to read, so it was changed for contrast.');
  return fixed;
}

/// Parses a .wsz. Throws [SkinError] with a user-facing message.
ImportedSkin importWsz(Uint8List bytes, String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.wal')) {
    throw SkinError('Modern Winamp skins (.wal) use scripts and XML layouts. They are not supported, and their scripts are never run.');
  }
  if (bytes.length > SkinLimits.maxArchiveBytes) throw SkinError('Skin file is larger than 10 MB');
  final entries = _listZip(bytes);
  _Entry? find(String n) => entries.where((e) => e.name.split('/').last.toLowerCase() == n).firstOrNull;
  if (entries.any((e) => e.name.toLowerCase().endsWith('skin.xml'))) {
    throw SkinError('This looks like a modern (.wal) skin. Only classic skins are supported.');
  }
  final rep = SkinReport();
  final pledit = find('pledit.txt');
  final main = find('main.bmp');
  final vis = find('viscolor.txt');
  if (pledit == null && main == null) throw SkinError('No classic skin files found (pledit.txt or main.bmp)');

  final colors = <String, Color>{};
  if (pledit != null) {
    final txt = latin1.decode(_read(bytes, pledit));
    for (final line in const LineSplitter().convert(txt)) {
      final i = line.indexOf('=');
      if (i <= 0) continue;
      final c = _hex(line.substring(i + 1));
      if (c != null) colors[line.substring(0, i).trim().toLowerCase()] = c;
    }
    rep.add('Playlist colours (pledit.txt)', colors.isEmpty ? Support.unsupported : Support.supported, colors.isEmpty ? 'No colours found' : '${colors.length} colours used for the screen');
  } else {
    rep.add('Playlist colours (pledit.txt)', Support.unsupported, 'Missing — defaults used');
  }

  Color? body;
  for (final e in entries.where((e) => e.name.toLowerCase().endsWith('.bmp'))) {
    final info = _bmp(_read(bytes, e), e.name); // validates every bitmap
    if (e == main) body = info.avg;
  }
  rep.add('Main window colour (main.bmp)', body != null ? Support.supported : main == null ? Support.unsupported : Support.partial,
      body != null ? 'Used for the body and wheel' : main == null ? 'Missing' : 'Compressed or unusual bitmap — default body colour used');

  Color? accent;
  if (vis != null) {
    final rows = [
      for (final l in const LineSplitter().convert(latin1.decode(_read(bytes, vis))))
        if (RegExp(r'^\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)').firstMatch(l) case final m?)
          Color.fromARGB(255, int.parse(m.group(1)!).clamp(0, 255), int.parse(m.group(2)!).clamp(0, 255), int.parse(m.group(3)!).clamp(0, 255)),
    ];
    if (rows.length > 3) accent = rows[3];
    rep.add('Visualizer colours (viscolor.txt)', accent != null ? Support.supported : Support.partial, accent != null ? 'Used as the accent colour' : 'Unreadable');
  }
  rep.add('Buttons, sliders and window shapes', Support.unsupported, 'RetroWheel keeps its own click-wheel controls');
  if (entries.any((e) => e.name.toLowerCase().endsWith('.cur'))) rep.add('Cursors', Support.unsupported, 'Ignored');

  final base = WheelPresets.all.first;
  final screen = colors['normalbg'] ?? base.screen;
  final bodyC = body ?? base.body;
  final highlight = colors['selectedbg'] ?? base.highlight;
  final dark = ThemeData.estimateBrightnessForColor(bodyC) == Brightness.dark;
  final theme = WheelTheme(
    id: 'skin',
    name: _title(fileName),
    glossy: true,
    colors: {
      ThemeSlot.backdrop: Color.lerp(bodyC, Colors.black, 0.55)!,
      ThemeSlot.body: bodyC,
      ThemeSlot.bodyShade: Color.lerp(bodyC, Colors.black, 0.25)!,
      ThemeSlot.screen: screen,
      ThemeSlot.screenText: _readable(colors['normal'] ?? base.screenText, screen, rep, 'Song text'),
      ThemeSlot.highlight: highlight,
      ThemeSlot.highlightText: _readable(colors['current'] ?? base.highlightText, highlight, rep, 'Selected text'),
      ThemeSlot.wheel: Color.lerp(bodyC, dark ? Colors.white : Colors.black, 0.12)!,
      ThemeSlot.wheelLabel: _readable(colors['normal'] ?? (dark ? Colors.white : Colors.black), Color.lerp(bodyC, dark ? Colors.white : Colors.black, 0.12)!, rep, 'Wheel labels'),
      ThemeSlot.center: bodyC,
      ThemeSlot.accent: accent ?? colors['current'] ?? base.accent,
    },
  );
  return ImportedSkin(theme.name, theme, rep);
}

String _title(String file) {
  final n = file.split(RegExp(r'[\\/]')).last.replaceAll(RegExp(r'\.wsz$', caseSensitive: false), '').replaceAll(RegExp(r'[_]+'), ' ').trim();
  final safe = n.replaceAll(RegExp(r'[^\w \-().]'), '');
  return safe.isEmpty ? 'Imported Skin' : (safe.length > 40 ? safe.substring(0, 40) : safe);
}
