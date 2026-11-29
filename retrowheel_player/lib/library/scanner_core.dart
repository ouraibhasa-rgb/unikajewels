import 'dart:io';
import 'dart:isolate';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:path/path.dart' as p;

import '../core/media_formats.dart';
import 'track.dart';

/// Pure-Dart scanning shared by the app and the headless Music Hub.
/// Directory names never worth descending into (system data, caches, trash).
const _skipDirs = {
  'android', '.thumbnails', '.trash', '.trashed', 'cache', 'lost+found',
  'node_modules', 'library', 'appdata', 'proc', 'sys', 'dev', '\$recycle.bin',
};

/// Walks [roots] in a background isolate and returns every media file found,
/// enriched with embedded tags where the container carries them.
/// Reads tags for one file (used after a Wi-Fi transfer or share).
Future<Track> describeFile(String path) async {
  final kind = MediaFormats.kindOf(path) ?? MediaKind.audio;
  final j = await Isolate.run(() => _describe(File(path), kind).toJson());
  return Track.tryFromJson(j) ?? Track.fromName(path, kind);
}

Future<List<Track>> scanRoots(List<String> roots) async {
  final raw = await Isolate.run(() => scanSync(roots));
  return raw.map(Track.tryFromJson).whereType<Track>().toList();
}

List<Map<String, Object?>> scanSync(List<String> roots) {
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

