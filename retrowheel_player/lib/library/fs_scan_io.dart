import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

export 'scanner_core.dart' show scanRoots, describeFile;
import 'package:path/path.dart' as p;

import 'track.dart' show isLocalPath;
import 'package:path_provider/path_provider.dart';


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

/// Why a library file cannot be opened, or null when it looks fine.
/// Only checks what the file system can tell us; decoding problems are
/// learned from real playback attempts.
Future<String?> fileProblem(String uri) async {
  if (!isLocalPath(uri)) return null; // content://, hub:, asset: — checked on play.
  try {
    final f = File(uri);
    if (!await f.exists()) {
      return await Directory(p.dirname(uri)).exists() ? 'missing' : 'storage';
    }
    if (await f.length() == 0) return 'empty';
    final r = await f.open();
    await r.close();
    return null;
  } on FileSystemException {
    return 'unreadable';
  }
}

Future<bool> dirExists(String path) async {
  try {
    return await Directory(path).exists();
  } catch (_) {
    return false;
  }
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

Future<String> appSupportDir() async => (await getApplicationSupportDirectory()).path;
