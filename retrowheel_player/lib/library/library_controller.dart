import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart' hide Track;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/media_formats.dart';
import 'fs_scan.dart';
import 'track.dart';

/// Owns the media library: persistence, scanning, importing, and the derived
/// views (songs, artists, albums, videos, favorites).
class LibraryController extends ChangeNotifier {
  LibraryController(this._prefs) {
    _load();
  }

  static const _kTracks = 'library.tracks.v1';
  static const _kFolders = 'library.folders.v1';
  static const _kFavorites = 'library.favorites.v1';

  final SharedPreferences _prefs;
  final Map<String, Track> _byUri = {};
  final Set<String> _favorites = {};
  final List<String> _folders = [];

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

  List<Track> get songs => _songs ??= _sorted(_byUri.values.where((t) => !t.isVideo));
  List<Track> get videos => _videos ??= _sorted(_byUri.values.where((t) => t.isVideo));
  List<Track> get favorites => songs.where((t) => _favorites.contains(t.uri)).toList()
    ..addAll(videos.where((t) => _favorites.contains(t.uri)));
  List<Track> get recentlyAdded => _recent ??= (_byUri.values.toList()
        ..sort((a, b) => b.addedAt.compareTo(a.addedAt)))
      .take(100)
      .toList();

  Map<String, List<Track>> get artists => _artists ??= _group(songs, (t) => t.displayArtist);

  Map<String, List<Track>> get albums => _albums ??= _group(songs, (t) => t.displayAlbum)
    ..updateAll((_, list) => list
      ..sort((a, b) {
        final n = (a.trackNo ?? 9999).compareTo(b.trackNo ?? 9999);
        return n != 0 ? n : _cmp(a.title, b.title);
      }));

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
    _artists = _albums = null;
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
      if (prune) {
        // Drop files that lived under a scanned root but are gone now.
        final stale = _byUri.keys
            .where((u) => roots.any((r) => u.startsWith(r)) && !foundUris.contains(u))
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
      return 'Found ${found.length} files ($added new${removed > 0 ? ', $removed removed' : ''})';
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
  Track withAddedAt(int at) => Track(
        uri: uri,
        title: title,
        artist: artist,
        album: album,
        kind: kind,
        durationMs: durationMs,
        trackNo: trackNo,
        addedAt: at,
      );
}
