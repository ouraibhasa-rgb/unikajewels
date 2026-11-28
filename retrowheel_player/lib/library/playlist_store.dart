import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../sync/playlist_crdt.dart';
import 'library_controller.dart';
import 'track.dart';

/// Result of adding tracks: how many were new vs already present.
class AddResult {
  const AddResult(this.added, this.duplicates);
  final int added;
  final int duplicates;
}

enum DuplicatePolicy { skip, keep }

/// Manual and smart playlists. Persists the op log (not snapshots) so the
/// same data drives offline edits and later device sync.
class PlaylistStore extends ChangeNotifier {
  PlaylistStore(this._prefs, this.library, {required String node}) : crdt = PlaylistCrdt(node) {
    _load();
  }

  static const _kOps = 'playlists.ops.v1';

  final SharedPreferences _prefs;
  final LibraryController library;
  final PlaylistCrdt crdt;

  void _load() {
    try {
      final raw = _prefs.getString(_kOps);
      if (raw != null) {
        for (final op in (jsonDecode(raw) as List).map(PlaylistOp.tryFromJson).whereType<PlaylistOp>()) {
          crdt.apply(op);
        }
      }
    } catch (_) {
      // Corrupt log: keep what parsed; never crash on launch.
    }
  }

  Future<void> _save() async {
    final ops = crdt.log.map((o) => o.toJson()).toList();
    await _prefs.setString(_kOps, jsonEncode(ops));
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  List<PlaylistState> get playlists => crdt.visible.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<PlaylistState> get manual => playlists.where((p) => p.kind == PlaylistKind.manual).toList();

  PlaylistState? byId(String id) {
    final p = crdt[id];
    return (p == null || p.deleted) ? null : p;
  }

  /// Tracks resolved against the local library. Entries whose track is not
  /// on this device are reported separately, never silently dropped.
  ({List<Track> playable, List<String> unavailable}) resolve(String id) {
    final p = byId(id);
    if (p == null) return (playable: const [], unavailable: const []);
    final playable = <Track>[];
    final missing = <String>[];
    for (final tid in p.trackIds) {
      final t = library.byStableId(tid);
      t == null ? missing.add(tid) : playable.add(t);
    }
    return (playable: playable, unavailable: missing);
  }

  String create(String name, {String description = '', String? cover, List<Track> tracks = const []}) {
    final clean = name.trim().isEmpty ? 'New Playlist' : name.trim();
    final id = crdt.create(clean, description: description, cover: cover);
    if (tracks.isNotEmpty) crdt.add(id, [for (final t in tracks) t.stableId]);
    _changed();
    return id;
  }

  void rename(String id, String name) {
    if (name.trim().isEmpty) return;
    crdt.update(id, name: name.trim());
    _changed();
  }

  void describe(String id, {String? description, String? cover}) {
    crdt.update(id, description: description, cover: cover);
    _changed();
  }

  int duplicatesIn(String id, List<Track> tracks) {
    final have = byId(id)?.trackIds.toSet() ?? {};
    return tracks.where((t) => have.contains(t.stableId)).length;
  }

  AddResult addTracks(String id, List<Track> tracks, {DuplicatePolicy duplicates = DuplicatePolicy.skip}) {
    final p = byId(id);
    if (p == null) return const AddResult(0, 0);
    final have = p.trackIds.toSet();
    final ids = <String>[];
    var dups = 0;
    for (final t in tracks) {
      final dup = have.contains(t.stableId) || ids.contains(t.stableId);
      if (dup) dups++;
      if (dup && duplicates == DuplicatePolicy.skip) continue;
      ids.add(t.stableId);
    }
    if (ids.isNotEmpty) crdt.add(id, ids);
    _changed();
    return AddResult(ids.length, dups);
  }

  /// Removes one playlist entry. The underlying file is never touched.
  void removeAt(String id, int index) {
    final p = byId(id);
    if (p == null) return;
    final o = p.ordered;
    if (index < 0 || index >= o.length) return;
    crdt.remove(id, o[index].entryId);
    _changed();
  }

  void move(String id, int from, int to) {
    final p = byId(id);
    if (p == null) return;
    final o = p.ordered;
    if (from < 0 || from >= o.length || from == to) return;
    crdt.move(id, o[from].entryId, to);
    _changed();
  }

  String duplicate(String id) {
    final nid = crdt.duplicate(id);
    _changed();
    return nid;
  }

  void delete(String id) {
    crdt.delete(id);
    _changed();
  }

  /// Extended M3U with relative-safe file paths for local tracks.
  String exportM3u(String id) {
    final p = byId(id);
    if (p == null) return '';
    final r = resolve(id);
    final b = StringBuffer('#EXTM3U\n#PLAYLIST:${p.name}\n');
    for (final t in r.playable) {
      final secs = t.durationMs == null ? -1 : (t.durationMs! / 1000).round();
      b.writeln('#EXTINF:$secs,${t.displayArtist} - ${t.title}');
      b.writeln(t.uri);
    }
    for (final m in r.unavailable) {
      b.writeln('# unavailable on this device: $m');
    }
    return b.toString();
  }

  /// Merges ops from another device (sync). Returns how many were new.
  int mergeRemote(Iterable<PlaylistOp> ops) {
    var n = 0;
    for (final op in ops) {
      if (crdt.apply(op)) n++;
    }
    if (n > 0) _changed();
    return n;
  }
}
