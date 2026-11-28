import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'fs_scan.dart' show readLyricsRaw;
import 'lyrics.dart';
import 'track.dart';

/// Lyrics linked to a song by its stable id, kept on this device.
/// Sources, in order: lyrics you added (file, paste or online), a sidecar
/// .lrc/.txt next to the file, the file's embedded lyrics tag.
class LyricsService {
  LyricsService(this._prefs, {http.Client? client}) : _c = client ?? http.Client();

  final SharedPreferences _prefs;
  final http.Client _c;
  static const maxBytes = 256 * 1024;

  /// Off by default: looking up lyrics sends the song's artist, title,
  /// album and length to lrclib.net.
  bool get onlineEnabled => _prefs.getBool('lyrics.online') ?? false;
  set onlineEnabled(bool v) => _prefs.setBool('lyrics.online', v);

  String _key(Track t) => 'lyrics.${t.stableId}';

  Future<Lyrics?> load(Track t) async {
    final saved = _prefs.getString(_key(t));
    if (saved != null) {
      final src = _prefs.getString('${_key(t)}.src') ?? 'added by you';
      return Lyrics.parse(saved, source: src);
    }
    final raw = await readLyricsRaw(t.uri);
    return raw == null ? null : Lyrics.parse(raw.$1, source: raw.$2);
  }

  bool hasSaved(Track t) => _prefs.containsKey(_key(t));

  /// Saves lyrics for this song (file, paste or online result).
  Future<String> save(Track t, String text, {required String source}) async {
    final clean = text.replaceAll('\u0000', '').trim();
    if (clean.isEmpty) return 'No lyrics text';
    if (utf8.encode(clean).length > maxBytes) return 'Lyrics are too long (max 256 KB)';
    await _prefs.setString(_key(t), clean);
    await _prefs.setString('${_key(t)}.src', source);
    final l = Lyrics.parse(clean);
    return 'Saved ${l.timed ? 'timed' : 'plain'} lyrics for "${t.title}"';
  }

  Future<void> remove(Track t) async {
    await _prefs.remove(_key(t));
    await _prefs.remove('${_key(t)}.src');
  }

  /// Looks the song up on LRCLIB (free, open, no account). Prefers an exact
  /// match by artist/title/album/length; falls back to a search and picks
  /// the closest length. Returns a message; never throws.
  Future<String> fetchOnline(Track t) async {
    if (!onlineEnabled) return 'Online lyrics are off. Turn on "Find Lyrics Online" first.';
    if (t.isVideo || t.title.trim().isEmpty) return 'Lyrics lookup needs a song title';
    const ua = {'user-agent': 'RetroWheel/1.1 (open-source music player)'};
    Map<String, Object?>? hit;
    try {
      final q = {
        'track_name': t.title,
        if (t.artist.isNotEmpty) 'artist_name': t.artist,
        if (t.album.isNotEmpty) 'album_name': t.album,
        if (t.durationMs != null) 'duration': '${(t.durationMs! / 1000).round()}',
      };
      if (q.containsKey('artist_name') && q.containsKey('album_name') && q.containsKey('duration')) {
        final r = await _c.get(Uri.https('lrclib.net', '/api/get', q), headers: ua).timeout(const Duration(seconds: 12));
        if (r.statusCode == 200) hit = (jsonDecode(r.body) as Map).cast<String, Object?>();
      }
      if (hit == null) {
        final r = await _c
            .get(Uri.https('lrclib.net', '/api/search', {'track_name': t.title, if (t.artist.isNotEmpty) 'artist_name': t.artist}), headers: ua)
            .timeout(const Duration(seconds: 12));
        if (r.statusCode != 200) return 'Lyrics service answered ${r.statusCode}. Try again later.';
        final list = (jsonDecode(r.body) as List).cast<Map>().map((m) => m.cast<String, Object?>()).toList();
        if (list.isEmpty) return 'No lyrics found online for "${t.title}"';
        final want = (t.durationMs ?? 0) / 1000;
        list.sort((a, b) {
          // Synced first, then closest length.
          final sa = a['syncedLyrics'] == null ? 1 : 0, sb = b['syncedLyrics'] == null ? 1 : 0;
          if (sa != sb) return sa - sb;
          return ((a['duration'] as num? ?? 0) - want).abs().compareTo(((b['duration'] as num? ?? 0) - want).abs());
        });
        hit = list.first;
      }
    } catch (_) {
      return 'Could not reach the lyrics service. Check your connection.';
    }
    if (hit['instrumental'] == true) return 'LRCLIB lists "${t.title}" as instrumental';
    final text = (hit['syncedLyrics'] as String?) ?? (hit['plainLyrics'] as String?);
    if (text == null || text.trim().isEmpty) return 'No lyrics found online for "${t.title}"';
    return save(t, text, source: 'LRCLIB (lrclib.net)');
  }
}
