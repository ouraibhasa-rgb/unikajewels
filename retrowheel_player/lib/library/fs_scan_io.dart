import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/media_formats.dart';
import 'track.dart';

/// Directory names never worth descending into (system data, caches, trash).
const _skipDirs = {
  'android', '.thumbnails', '.trash', '.trashed', 'cache', 'lost+found',
  'node_modules', 'library', 'appdata', 'proc', 'sys', 'dev', '\$recycle.bin',
};

/// Walks [roots] in a background isolate and returns every media file found,
/// enriched with embedded tags where the container carries them.
Future<List<Track>> scanRoots(List<String> roots) async {
  final raw = await Isolate.run(() => _scanSync(roots));
  return raw.map(Track.tryFromJson).whereType<Track>().toList();
}

List<Map<String, Object?>> _scanSync(List<String> roots) {
  final out = <Map<String, Object?>>[];
  final seen = <String>{};
  for (final root in roots) {
    _walk(Directory(root), 0, out, seen);
  }
  return out;
}

void _walk(Directory dir, int depth, List<Map<String, Object?>> out, Set<String> seen) {
  if (depth > 14) return;
  List<FileSystemEntity> children;
  try {
    children = dir.listSync(followLinks: false);
  } catch (_) {
    return; // Permission denied or vanished: skip this branch only.
  }
  // A ".nomedia" marker means "do not index" by Android convention.
  if (children.any((e) => p.basename(e.path) == '.nomedia')) return;
  for (final entity in children) {
    final name = p.basename(entity.path);
    if (entity is Directory) {
      if (name.startsWith('.') || _skipDirs.contains(name.toLowerCase())) continue;
      _walk(entity, depth + 1, out, seen);
    } else if (entity is File) {
      final kind = MediaFormats.kindOf(name);
      if (kind == null || !seen.add(entity.path)) continue;
      out.add(_describe(entity, kind).toJson());
    }
  }
}

Track _describe(File file, MediaKind kind) {
  final base = Track.fromName(file.path, kind);
  if (kind != MediaKind.audio) return base;
  try {
    final tags = readMetadata(file, getImage: false);
    return base.copyWith(
      title: _clean(tags.title) ?? base.title,
      artist: _clean(tags.artist) ?? _clean(tags.albumArtist) ?? base.artist,
      album: _clean(tags.album) ?? base.album,
      durationMs: tags.duration?.inMilliseconds,
      trackNo: tags.trackNumber ?? base.trackNo,
      albumArtist: _clean(tags.albumArtist) ?? '',
      genre: tags.genres.map(_clean).whereType<String>().firstOrNull ?? '',
      discNo: tags.discNumber,
      year: tags.year?.year,
    );
  } catch (_) {
    return base; // Untagged or exotic container: filename info is enough.
  }
}

String? _clean(String? s) {
  final t = s?.replaceAll('\u0000', '').trim();
  return (t == null || t.isEmpty) ? null : t;
}

/// Places a player would normally find media on this platform.
Future<List<String>> defaultScanRoots() async {
  final roots = <String>[];
  if (Platform.isAndroid) {
    roots.add('/storage/emulated/0');
    // Removable SD cards / USB OTG volumes mount as siblings under /storage.
    try {
      for (final e in Directory('/storage').listSync(followLinks: false)) {
        final n = p.basename(e.path);
        if (e is Directory && n != 'emulated' && n != 'self') roots.add(e.path);
      }
    } catch (_) {}
  } else if (Platform.isIOS) {
    // Files dropped in via the Files app or Finder file sharing.
    roots.add((await getApplicationDocumentsDirectory()).path);
  } else {
    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home != null) {
      for (final d in ['Music', 'Videos', 'Movies', 'Downloads']) {
        final dir = Directory(p.join(home, d));
        if (dir.existsSync()) roots.add(dir.path);
      }
    }
  }
  return roots;
}

Future<bool> fileExists(String uri) async {
  if (uri.contains('://')) return true; // content:// etc. — let the engine decide.
  return File(uri).exists();
}

/// iOS hands out picked files in a purgeable temp dir; copy them into the
/// app's Documents/Imported folder so the library survives restarts.
Future<String?> persistPickedFile(String sourcePath, String name) async {
  if (!Platform.isIOS) return sourcePath;
  try {
    final docs = await getApplicationDocumentsDirectory();
    final dest = Directory(p.join(docs.path, 'Imported'));
    await dest.create(recursive: true);
    var target = p.join(dest.path, name);
    var i = 1;
    while (await File(target).exists()) {
      target = p.join(dest.path, '${p.basenameWithoutExtension(name)} ($i)${p.extension(name)}');
      i++;
    }
    await File(sourcePath).copy(target);
    return target;
  } catch (_) {
    return null;
  }
}

/// Lazily extracts embedded cover art for the Now Playing screen.
Future<Uint8List?> readArtwork(String uri) async {
  if (uri.contains('://')) return null;
  try {
    return await Isolate.run(() {
      final tags = readMetadata(File(uri), getImage: true);
      return tags.pictures.isEmpty ? null : tags.pictures.first.bytes;
    });
  } catch (_) {
    return null;
  }
}


/// Sidecar `.lrc` (preferred) or `.txt` next to the file, else the embedded
/// lyrics tag. Returns raw text plus a source label; parsing happens in
/// [Lyrics.parse].
Future<(String, String)?> readLyricsRaw(String uri) async {
  if (uri.contains('://')) return null;
  try {
    final base = p.withoutExtension(uri);
    for (final ext in const ['.lrc', '.LRC', '.txt']) {
      final f = File('$base$ext');
      if (await f.exists() && await f.length() < 512 * 1024) {
        return (await f.readAsString(), 'file $ext');
      }
    }
    final embedded = await Isolate.run(() => readMetadata(File(uri), getImage: false).lyrics);
    if (embedded != null && embedded.trim().isNotEmpty) return (embedded, 'embedded tag');
  } catch (_) {}
  return null;
}
