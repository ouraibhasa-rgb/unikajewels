import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as hash;
import 'package:http/http.dart' as http;

/// Minimal OpenSubsonic client (Navidrome, Gonic, Airsonic and others).
/// Uses salted-token auth; the password stays in secure storage on this
/// device and is never sent in clear text.
class SubsonicSong {
  SubsonicSong(this.id, this.title, this.artist, this.album, {this.track, this.disc, this.year, this.genre, this.seconds, this.suffix, this.size, this.albumArtist});
  final String id, title, artist, album;
  final int? track, disc, year, seconds, size;
  final String? genre, suffix, albumArtist;
}

class SubsonicClient {
  SubsonicClient(this.baseUrl, this.user, this.password, {http.Client? client}) : _c = client ?? http.Client();
  final String baseUrl;
  final String user;
  final String password;
  final http.Client _c;

  Map<String, String> _auth() {
    final salt = List.generate(12, (_) => Random.secure().nextInt(36).toRadixString(36)).join();
    return {'u': user, 't': hash.md5.convert(utf8.encode(password + salt)).toString(), 's': salt, 'v': '1.16.1', 'c': 'retrowheel', 'f': 'json'};
  }

  Uri _u(String view, [Map<String, String> q = const {}]) =>
      Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}/rest/$view').replace(queryParameters: {..._auth(), ...q});

  Future<Map<String, Object?>> _get(String view, [Map<String, String> q = const {}]) async {
    final r = await _c.get(_u(view, q)).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw Exception('Server answered ${r.statusCode}');
    final j = (jsonDecode(r.body) as Map)['subsonic-response'] as Map?;
    if (j == null) throw Exception('Not a Subsonic server');
    if (j['status'] != 'ok') throw Exception('${(j['error'] as Map?)?['message'] ?? 'Subsonic error'}');
    return j.cast<String, Object?>();
  }

  Future<bool> ping() async {
    await _get('ping.view');
    return true;
  }

  /// Lists songs page by page (OpenSubsonic allows an empty search3 query).
  Future<List<SubsonicSong>> allSongs({int pageSize = 500, int max = 50000}) async {
    final out = <SubsonicSong>[];
    for (var offset = 0; offset < max; offset += pageSize) {
      final j = await _get('search3.view', {'query': '', 'songCount': '$pageSize', 'songOffset': '$offset', 'artistCount': '0', 'albumCount': '0'});
      final songs = ((j['searchResult3'] as Map?)?['song'] as List?) ?? const [];
      for (final s in songs.cast<Map>()) {
        out.add(SubsonicSong('${s['id']}', '${s['title'] ?? ''}', '${s['artist'] ?? ''}', '${s['album'] ?? ''}',
            track: s['track'] as int?, disc: s['discNumber'] as int?, year: s['year'] as int?, genre: s['genre'] as String?,
            seconds: s['duration'] as int?, suffix: s['suffix'] as String?, size: s['size'] as int?, albumArtist: s['albumArtist'] as String?));
      }
      if (songs.length < pageSize) break;
    }
    return out;
  }

  /// Stream URL with a fresh salted token. format=raw requests the original
  /// file; a bitrate asks the server to transcode.
  String streamUrl(String id, {int? maxBitRate}) =>
      _u('stream.view', {'id': id, if (maxBitRate == null) 'format': 'raw', if (maxBitRate != null) 'maxBitRate': '$maxBitRate'}).toString();
}
