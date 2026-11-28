import 'dart:convert';

import '../insights/insights_service.dart';
import '../insights/recommender.dart';
import '../library/library_controller.dart';
import '../library/playlist_store.dart';
import '../library/track.dart';
import '../player/playback_controller.dart';
import 'tools.dart';

/// Devices as the Brain may see them (implemented by the devices module).
abstract class DeviceDirectory {
  List<Map<String, Object?>> describe();
  bool exists(String id);
  Future<String> handoff(String deviceId);
}

class NoDevices implements DeviceDirectory {
  @override
  List<Map<String, Object?>> describe() => const [];
  @override
  bool exists(String id) => false;
  @override
  Future<String> handoff(String deviceId) async => 'No paired devices';
}

/// A change that needs the user's approval before it happens.
class Proposal {
  Proposal(this.call, this.title, this.preview);
  final ToolCall call;
  final String title;
  final List<String> preview;
}

/// Executes *validated* tool calls through the app's normal services. It
/// never touches storage directly and has no file/metadata write paths.
class ToolExecutor {
  ToolExecutor({
    required this.library,
    required this.playback,
    required this.playlists,
    InsightsService? insights,
    InsightsService? Function()? insightsOf,
    DeviceDirectory? devices,
    bool Function(Track t)? availableOffline,
  })  : _insightsOf = insightsOf ?? (() => insights),
        devices = devices ?? NoDevices(),
        availableOffline = availableOffline ?? ((t) => !t.uri.startsWith('hub:'));

  final LibraryController library;
  final PlaybackController playback;
  final PlaylistStore playlists;
  final InsightsService? Function() _insightsOf;

  /// Resolved per call: the active listener can change at runtime.
  InsightsService? get insights => _insightsOf();
  DeviceDirectory devices;
  final bool Function(Track t) availableOffline;

  late final validator = ToolValidator(
    trackExists: (id) => library.byStableId(id) != null,
    playlistExists: (id) => playlists.byId(id) != null,
    deviceExists: devices.exists,
  );

  /// Minimal, sanitized metadata (no paths, no file names).
  Map<String, Object?> _t(Track t) => {
        'id': t.stableId,
        'title': sanitizeTag(t.title),
        'artist': sanitizeTag(t.displayArtist),
        'album': sanitizeTag(t.displayAlbum),
        if (t.genre.isNotEmpty) 'genre': sanitizeTag(t.genre, max: 40),
        if (t.durationMs != null) 'seconds': (t.durationMs! / 1000).round(),
      };

  List<Track> _tracks(Object? ids) => [for (final id in (ids as List).cast<String>()) library.byStableId(id)!];

  Proposal? proposalFor(ToolCall c) {
    final spec = validator.validate(c);
    if (spec.risk != ToolRisk.confirm) return null;
    final tracks = _tracks(c.args['track_ids']);
    final preview = [for (final t in tracks.take(50)) '${t.title} — ${t.displayArtist}', if (tracks.length > 50) '…and ${tracks.length - 50} more'];
    if (c.name == 'create_playlist') return Proposal(c, 'Create playlist "${c.args['name']}" with ${tracks.length} songs?', preview);
    final p = playlists.byId(c.args['playlist_id'] as String)!;
    final dups = playlists.duplicatesIn(p.id, tracks);
    return Proposal(c, 'Add ${tracks.length} songs to "${p.name}"?${dups > 0 ? ' ($dups already there will be skipped)' : ''}', preview);
  }

  /// Runs a validated call. Confirm-tier calls only run when [confirmed].
  Future<String> run(ToolCall c, {bool confirmed = false}) async {
    final spec = validator.validate(c);
    if (spec.risk == ToolRisk.confirm && !confirmed) throw ValidationError('Needs user confirmation');
    final a = c.args;
    switch (c.name) {
      case 'search_library':
        final hits = library.search(a['query'] as String, includeVideos: false, limit: (a['limit'] as int?) ?? 25);
        return jsonEncode({'tracks': hits.map(_t).toList()});
      case 'build_mix':
        final ins = insights;
        if (ins == null) return jsonEncode({'track_ids': [], 'note': 'Listening history is unavailable.'});
        final kind = MixKind.values.firstWhere((k) => k.name == a['kind']);
        final minDays = a['min_days_since_played'] as int?;
        final now = DateTime.now();
        var pool = library.songs;
        if (minDays != null) {
          final cutoff = now.toUtc().millisecondsSinceEpoch - minDays * 86400000;
          pool = pool.where((t) {
            final st = ins.profile.tracks[t.stableId];
            return st == null || st.lastPlayed == 0 || st.lastPlayed < cutoff;
          }).toList();
        }
        var res = Recommender(profile: ins.profile, favorites: ins.favoriteIds).build(kind, pool, now,
            RecOptions(targetMinutes: a['minutes'] as int?, mood: a['mood'] as String?, familiarity: ins.mixes.familiarity, maxPerArtist: ins.mixes.maxPerArtist, excludeTracks: ins.mixes.excludeTracks));
        String? note = res.note;
        if (res.items.isEmpty && kind == MixKind.mood) {
          note = 'No songs are tagged "${a['mood']}" yet (choose Mood or Activity while listening). Using your balanced mix instead.';
          res = Recommender(profile: ins.profile, favorites: ins.favoriteIds).build(MixKind.balanced, pool, now, RecOptions(targetMinutes: a['minutes'] as int?));
        }
        return jsonEncode({
          'track_ids': [for (final r in res.items) r.track.stableId],
          'tracks': [for (final r in res.items.take(30)) {..._t(r.track), 'why': r.reason}],
          'note': ?note,
        });
      case 'get_listening_summary':
        final ins = insights;
        final hours = ins?.profile.hourTotals ?? List.filled(24, 0);
        var best = 0;
        for (var h = 1; h < 24; h++) {
          if (hours[h] > hours[best]) best = h;
        }
        return jsonEncode({
          'qualifying_plays': ins?.profile.totalQualifying ?? 0,
          'tracks_played': ins?.profile.tracks.values.where((s) => s.plays > 0).length ?? 0,
          'top_time': '${best.toString().padLeft(2, '0')}:00–${((best + 1) % 24).toString().padLeft(2, '0')}:00',
          'library_songs': library.songs.length,
        });
      case 'list_playlists':
        return jsonEncode({'playlists': [for (final p in playlists.playlists) {'id': p.id, 'name': sanitizeTag(p.name), 'songs': p.trackIds.length}]});
      case 'check_offline':
        final pid = a['playlist_id'] as String;
        final r = playlists.resolve(pid);
        final off = [
          ...r.unavailable.map((id) => {'id': id, 'title': 'Not on this device'}),
          for (final t in r.playable.where((t) => !availableOffline(t))) _t(t),
        ];
        return jsonEncode({'name': sanitizeTag(playlists.byId(pid)!.name), 'total': r.playable.length + r.unavailable.length, 'unavailable': off});
      case 'find_duplicate_albums':
        return jsonEncode({'groups': duplicateAlbums(library.songs)});
      case 'list_devices':
        return jsonEncode({'devices': devices.describe()});
      case 'play_tracks':
        await playback.playQueue(_tracks(a['track_ids']), 0, shuffle: a['shuffle'] == true);
        return jsonEncode({'message': 'Playing ${(a['track_ids'] as List).length} songs.'});
      case 'queue_tracks':
        final tr = _tracks(a['track_ids']);
        a['position'] == 'next' ? await playback.playNext(tr) : await playback.addToQueue(tr);
        return jsonEncode({'message': 'Added ${tr.length} songs ${a['position'] == 'next' ? 'to play next' : 'to Up Next'}.'});
      case 'set_sleep_timer':
        final m = a['minutes'] as int;
        playback.setSleepTimer(m == 0 ? null : Duration(minutes: m));
        return jsonEncode({'message': m == 0 ? 'Sleep timer off.' : 'Music will pause in $m minutes.'});
      case 'continue_on_device':
        return jsonEncode({'message': await devices.handoff(a['device_id'] as String)});
      case 'create_playlist':
        final tr = _tracks(a['track_ids']);
        final id = playlists.create(a['name'] as String, description: (a['description'] as String?) ?? 'Made with Music Brain', tracks: tr);
        return jsonEncode({'message': 'Created "${a['name']}" with ${tr.length} songs.', 'playlist_id': id});
      case 'add_to_playlist':
        final r = playlists.addTracks(a['playlist_id'] as String, _tracks(a['track_ids']));
        return jsonEncode({'message': 'Added ${r.added} songs${r.duplicates > 0 ? ', skipped ${r.duplicates} duplicates' : ''}.'});
    }
    throw ValidationError('Unhandled tool ${c.name}');
  }
}

/// Albums that differ only by case, punctuation, or edition suffixes.
List<Map<String, Object?>> duplicateAlbums(List<Track> songs) {
  String norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'\((?:\d{4}\s*)?(?:remaster(?:ed)?|deluxe(?: edition)?|expanded|anniversary edition|bonus tracks?)[^)]*\)|\[[^\]]*\]'), '')
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();
  final groups = <String, Map<String, int>>{};
  for (final t in songs) {
    if (t.album.isEmpty) continue;
    final k = '${norm(t.groupArtist)}|${norm(t.album)}';
    groups.putIfAbsent(k, () => {})[t.album] = (groups[k]![t.album] ?? 0) + 1;
  }
  return [
    for (final g in groups.values.where((g) => g.length > 1))
      {
        'names': [for (final n in g.keys) sanitizeTag(n)],
        // Suggest the spelling with the most tracks; never applied automatically.
        'suggested': sanitizeTag((g.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key),
      },
  ];
}
