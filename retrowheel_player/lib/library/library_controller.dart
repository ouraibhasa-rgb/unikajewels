import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart' hide Track;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/media_formats.dart';
import 'fs_scan.dart';
import 'track.dart';

enum ContentType { music, audiobook, podcast }

/// Owns the media library: persistence, scanning, importing, and the derived
/// views (songs, artists, albums, videos, favorites).
class LibraryController extends ChangeNotifier {
  LibraryController(this._prefs) {
    _load();
  }

  static const _kTracks = 'library.tracks.v1';
  static const _kFolders = 'library.folders.v1';
  static const _kFavorites = 'library.favorites.v1';
  static const _kTypes = 'library.contentType.v1';

  final SharedPreferences _prefs;
  final Map<String, Track> _byUri = {};
  final Set<String> _favorites = {};
  final List<String> _folders = [];

  /// User choices per album: 'audiobook' | 'podcast' | 'music'.
  final Map<String, String> _typeOverrides = {};

  bool _busy = false;
  String? _status;
  int _revision = 0;

  bool get busy => _busy;
  String? get status => _status;

  /// Bumped on every change so UI caches know when to rebuild lists.
  int get revision => _revision;
  List<String> get folders => List.unmodifiable(_folders);
  int get count => _byUri.length;

  // ---------------------------------------------------------------- views
  List<Track>? _songs, _videos, _recent;
  Map<String, List<Track>>? _artists, _albums;

  /// Music only: audiobooks and podcasts are kept out of Songs, shuffle,
  /// artists/albums/genres, mixes and recommendations.
  List<Track> get songs => _songs ??= _sorted(_byUri.values.where((t) => !t.isVideo && contentTypeOf(t) == ContentType.music));

  // ---------------------------------------------------- spoken content
  static String albumKey(Track t) => '${t.displayAlbum.toLowerCase()}|${(t.albumArtist.isNotEmpty ? t.albumArtist : t.displayArtist).toLowerCase()}';

  ContentType contentTypeOf(Track t) {
    if (t.isVideo) return ContentType.music;
    final o = _typeOverrides[albumKey(t)];
    if (o != null) return ContentType.values.firstWhere((c) => c.name == o, orElse: () => ContentType.music);
    final ext = MediaFormats.extensionOf(t.uri);
    final g = t.genre.toLowerCase();
    final path = t.uri.toLowerCase();
    if (ext == 'm4b' || g.contains('audiobook') || g.contains('audio book') || g.contains('hörbuch') || path.contains('/audiobooks/')) return ContentType.audiobook;
    if (g.contains('podcast') || path.contains('/podcasts/')) return ContentType.podcast;
    return ContentType.music;
  }

  bool isSpoken(Track t) => contentTypeOf(t) != ContentType.music;

  void setContentType(Track anyTrackOfAlbum, ContentType type) {
    _typeOverrides[albumKey(anyTrackOfAlbum)] = type.name;
    _prefs.setString(_kTypes, jsonEncode(_typeOverrides));
    _changed(save: false);
  }

  /// Books (or podcast shows): one album each, files in disc/track order
  /// (then natural file-name order).
  List<({String key, String title, String author, List<Track> tracks})> spokenGroups(ContentType type) {
    final map = <String, List<Track>>{};
    for (final t in _byUri.values) {
      if (!t.isVideo && contentTypeOf(t) == type) map.putIfAbsent(albumKey(t), () => []).add(t);
    }
    final out = [
      for (final e in map.entries)
        (
          key: e.key,
          title: e.value.first.displayAlbum,
          author: e.value.first.albumArtist.isNotEmpty ? e.value.first.albumArtist : e.value.first.displayArtist,
          tracks: e.value..sort((a, b) {
              // Disc, then track number when both files have one, then the
              // file name in natural order ("Part 2" before "Part 10").
              final d = (a.discNo ?? 1).compareTo(b.discNo ?? 1);
              if (d != 0) return d;
              if (a.trackNo != null && b.trackNo != null && a.trackNo != b.trackNo && a.trackNo! > 0 && b.trackNo! > 0) return a.trackNo!.compareTo(b.trackNo!);
              return _natural(a.uri, b.uri);
            }),
        ),
    ]..sort((a, b) => _cmp(a.title, b.title));
    return out;
  }

  static int _natural(String a, String b) {
    final ra = RegExp(r'(\d+)|(\D+)');
    final pa = ra.allMatches(a.toLowerCase()).toList(), pb = ra.allMatches(b.toLowerCase()).toList();
    for (var i = 0; i < pa.length && i < pb.length; i++) {
      final x = pa[i].group(0)!, y = pb[i].group(0)!;
      final nx = int.tryParse(x), ny = int.tryParse(y);
      final c = nx != null && ny != null ? nx.compareTo(ny) : x.compareTo(y);
      if (c != 0) return c;
    }
    return pa.length.compareTo(pb.length);
  }
  List<Track> get videos => _videos ??= _sorted(_byUri.values.where((t) => t.isVideo));
  List<Track> get favorites => songs.where((t) => _favorites.contains(t.uri)).toList()
    ..addAll(videos.where((t) => _favorites.contains(t.uri)));
  List<Track> get recentlyAdded => _recent ??= (_byUri.values.toList()
        ..sort((a, b) => b.addedAt.compareTo(a.addedAt)))
      .take(100)
      .toList();

  Map<String, List<Track>> get artists => _artists ??= _group(songs, (t) => t.displayArtist)
    ..updateAll((_, list) => list..sort((a, b) {
      final al = _cmp(a.album, b.album);
      return al != 0 ? al : Track.albumOrder(a, b);
    }));

  /// Albums keyed by title; multi-disc sets merge and sort disc → track.
  /// Compilations (many artists, one album title) stay one album.
  Map<String, List<Track>> get albums => _albums ??= _group(songs, (t) => t.displayAlbum)
    ..updateAll((_, list) => list..sort(Track.albumOrder));

  Map<String, List<Track>>? _genres;
  Map<String, List<Track>> get genres => _genres ??= _group(songs, (t) => t.displayGenre);

  /// True when an album's tracks span several artists without an album artist.
  bool isCompilation(String album) {
    final list = albums[album];
    if (list == null || list.isEmpty) return false;
    if (list.any((t) => t.compilation)) return true;
    return list.every((t) => t.albumArtist.isEmpty) && list.map((t) => t.artist).toSet().length > 2;
  }

  Track? byStableId(String id) => _byStable[id];
  Map<String, Track> get _byStable => __byStable ??= {for (final t in _byUri.values) t.stableId: t};
  Map<String, Track>? __byStable;
  Iterable<Track> get all => _byUri.values;

  /// Case-insensitive search across title/artist/album/genre; every word
  /// must match. Titles that start with the query rank first.
  List<Track> search(String query, {bool includeVideos = true, int limit = 200}) {
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];
    final hits = _byUri.values
        .where((t) => includeVideos || !t.isVideo)
        .where((t) => words.every(t.searchText.contains))
        .toList()
      ..sort((a, b) {
        final q = words.first;
        final pa = a.title.toLowerCase().startsWith(q) ? 0 : 1;
        final pb = b.title.toLowerCase().startsWith(q) ? 0 : 1;
        return pa != pb ? pa - pb : _cmp(a.title, b.title);
      });
    return hits.take(limit).toList();
  }

  bool isFavorite(Track t) => _favorites.contains(t.uri);

  static int _cmp(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

  static List<Track> _sorted(Iterable<Track> it) => it.toList()..sort((a, b) => _cmp(a.title, b.title));

  static Map<String, List<Track>> _group(List<Track> src, String Function(Track) key) {
    final map = <String, List<Track>>{};
    for (final t in src) {
      map.putIfAbsent(key(t), () => []).add(t);
    }
    final keys = map.keys.toList()..sort(_cmp);
    return {for (final k in keys) k: map[k]!};
  }

  // ---------------------------------------------------------- persistence
  void _load() {
    try {
      final raw = _prefs.getString(_kTracks);
      if (raw != null) {
        for (final t in (jsonDecode(raw) as List).map(Track.tryFromJson).whereType<Track>()) {
          _byUri[t.uri] = t;
        }
      }
    } catch (_) {
      // Corrupt store: start fresh rather than crash on launch.
    }
    _folders.addAll(_prefs.getStringList(_kFolders) ?? const []);
    _favorites.addAll(_prefs.getStringList(_kFavorites) ?? const []);
    try {
      (jsonDecode(_prefs.getString(_kTypes) ?? '{}') as Map).forEach((k, v) => _typeOverrides['$k'] = '$v');
    } catch (_) {}
    _changed(save: false);
  }

  Future<void> _save() async {
    final list = _byUri.values.where((t) => t.isPersistable).map((t) => t.toJson()).toList();
    await _prefs.setString(_kTracks, jsonEncode(list));
    await _prefs.setStringList(_kFolders, _folders);
    await _prefs.setStringList(_kFavorites, _favorites.toList());
  }

  void _changed({bool save = true}) {
    _songs = _videos = _recent = null;
    _artists = _albums = _genres = null;
    __byStable = null;
    _revision++;
    notifyListeners();
    if (save) _save();
  }

  void _setBusy(bool busy, [String? status]) {
    _busy = busy;
    _status = status;
    notifyListeners();
  }

  // ------------------------------------------------------------ mutations
  /// Adds or replaces tracks. Exposed for tests and importers.
  void addTracks(Iterable<Track> tracks) {
    for (final t in tracks) {
      final prev = _byUri[t.uri];
      _byUri[t.uri] = prev == null ? t : t.withAddedAt(prev.addedAt);
    }
    _changed();
  }

  /// Replaces every track whose uri starts with [prefix] (one remote
  /// source, e.g. a hub) with [tracks]. Local files are untouched.
  void replaceSource(String prefix, List<Track> tracks) {
    final keepAdded = {for (final e in _byUri.entries) if (e.key.startsWith(prefix)) e.key: e.value.addedAt};
    _byUri.removeWhere((uri, _) => uri.startsWith(prefix));
    for (final t in tracks) {
      final at = keepAdded[t.uri];
      _byUri[t.uri] = at == null ? t : t.withAddedAt(at);
    }
    _changed();
  }

  void toggleFavorite(Track t) {
    if (!_favorites.remove(t.uri)) _favorites.add(t.uri);
    _changed();
  }

  void clear() {
    _byUri.clear();
    _favorites.clear();
    _folders.clear();
    _changed();
  }

  /// Points [t] at a new file (the user located a moved file). Favourites
  /// follow; playlists and history use the stable id, so they keep working
  /// as long as the tags match.
  Track relink(Track t, String newUri) {
    final moved = t.copyWith(uri: newUri);
    _byUri.remove(t.uri);
    _byUri[newUri] = moved;
    if (_favorites.remove(t.uri)) _favorites.add(newUri);
    _changed();
    return moved;
  }

  void remove(Track t) {
    _byUri.remove(t.uri);
    _favorites.remove(t.uri);
    _changed();
  }

  // ------------------------------------------------------------- scanning
  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> _ensureMediaPermission() async {
    if (!_isAndroid) return true;
    // Android 13+: granular media permissions. <=12: legacy storage permission.
    final statuses = await [Permission.audio, Permission.videos, Permission.storage].request();
    return statuses.values.any((s) => s.isGranted || s.isLimited);
  }

  /// Scans the standard media locations plus any folders the user added.
  Future<String> scanDevice() async {
    if (kIsWeb) return 'Use "Add Files" in the browser';
    if (!await _ensureMediaPermission()) {
      return 'Permission denied — allow Music & Videos access in system settings';
    }
    final roots = {...await defaultScanRoots(), ..._folders}.toList();
    return _scan(roots, prune: true);
  }

  /// Rescans [roots] with pruning (Scan Device without the permission
  /// prompt and default roots). Used by tests and the hub.
  Future<String> scanDeviceRoots(List<String> roots) => _scan(roots, prune: true);

  Future<String> addFolder() async {
    if (kIsWeb) return 'Folders are not available on the web';
    if (!await _ensureMediaPermission()) return 'Permission denied';
    // ignore: deprecated_member_use
    final dir = await FilePicker.getDirectoryPath(dialogTitle: 'Choose a media folder');
    if (dir == null || dir.isEmpty) return 'Cancelled';
    if (!_folders.contains(dir)) _folders.add(dir);
    return _scan([dir], prune: false);
  }

  Future<String> _scan(List<String> roots, {required bool prune}) async {
    if (_busy) return 'Already scanning…';
    _setBusy(true, 'Scanning…');
    try {
      final found = await scanRoots(roots);
      final foundUris = found.map((t) => t.uri).toSet();
      var removed = 0;
      var kept = 0;
      if (prune) {
        // Drop files that lived under a scanned root but are gone now —
        // unless that storage is unavailable (SD card or USB drive not
        // mounted): those stay, so playlists and history are not lost.
        final present = <String>[];
        for (final r in roots) {
          if (await dirExists(r)) present.add(r);
        }
        kept = _byUri.keys.where((u) => roots.any((r) => u.startsWith(r)) && !present.any((r) => u.startsWith(r))).length;
        final stale = _byUri.keys
            .where((u) => present.any((r) => u.startsWith(r)) && !foundUris.contains(u))
            .toList();
        for (final u in stale) {
          _byUri.remove(u);
        }
        removed = stale.length;
      }
      final before = _byUri.length;
      for (final t in found) {
        final prev = _byUri[t.uri];
        _byUri[t.uri] = prev == null ? t : t.withAddedAt(prev.addedAt);
      }
      final added = _byUri.length - before;
      _changed();
      return 'Found ${found.length} files ($added new${removed > 0 ? ', $removed removed' : ''}'
          '${kept > 0 ? ', $kept kept on unavailable storage' : ''})';
    } catch (e) {
      return 'Scan failed: $e';
    } finally {
      _setBusy(false);
    }
  }

  /// Opens the system picker for any audio/video file(s).
  Future<String> addFiles() async {
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Add music & videos',
      type: FileType.any,
    );
    if (picked.isEmpty) return 'Cancelled';
    _setBusy(true, 'Importing…');
    final tracks = <Track>[];
    var skipped = 0;
    try {
      for (final f in picked) {
        final kind = MediaFormats.kindOf(f.name);
        if (kind == null) {
          skipped++;
          continue;
        }
        String? uri;
        if (kIsWeb) {
          // Browser: wrap the bytes in a session blob URL.
          final media = await Media.memory(await f.readAsBytes());
          uri = media.uri;
        } else if (f.path != null) {
          uri = await persistPickedFile(f.path!, f.name);
        } else {
          uri = f.uri.toString(); // Android content:// — the engine opens it.
        }
        if (uri == null) {
          skipped++;
          continue;
        }
        tracks.add(Track.fromName(uri, kind, name: f.name));
      }
    } finally {
      _setBusy(false);
    }
    if (tracks.isNotEmpty) addTracks(tracks);
    return 'Added ${tracks.length}${skipped > 0 ? ', skipped $skipped unsupported' : ''}';
  }

  /// Re-reads cover art for [t] (cached by the caller).
  Future<Uint8List?> artworkFor(Track t) => t.isVideo ? Future.value(null) : readArtwork(t.uri);
}

extension on Track {
  Track withAddedAt(int at) => copyWith(addedAt: at);
}
