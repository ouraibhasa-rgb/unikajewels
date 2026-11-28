import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../core/media_formats.dart';

/// A playable item in the library (song or video).
/// True for plain file paths (incl. Windows `C:\`), false for `hub:`,
/// `subsonic:`, `content://`, `asset:` and other URIs.
bool isLocalPath(String uri) => !RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]+:').hasMatch(uri);

class Track {
  Track({
    required this.uri,
    required this.title,
    required this.kind,
    this.artist = '',
    this.album = '',
    this.durationMs,
    this.trackNo,
    this.albumArtist = '',
    this.genre = '',
    this.discNo,
    this.year,
    this.compilation = false,
    int? addedAt,
  }) : addedAt = addedAt ?? DateTime.now().millisecondsSinceEpoch;

  /// Absolute file path, `content://` uri, or `blob:` url. Doubles as id.
  final String uri;
  final String title;
  final String artist;
  final String album;
  final MediaKind kind;
  final int? durationMs;
  final int? trackNo;
  final int addedAt;
  final String albumArtist;
  final String genre;
  final int? discNo;
  final int? year;

  /// Various-artists album (tag or detected); sorts under album artist.
  final bool compilation;

  /// Local handle (path / content uri). Never synchronised between devices.
  String get id => uri;

  /// Device-independent identity used for history, sync, handoff and AI
  /// tool calls. Derived from normalised metadata (not the file path), so
  /// the same song resolves to the same id on every device.
  late final String stableId = computeStableId(
      artist: albumArtist.isNotEmpty && compilation ? albumArtist : artist,
      album: album,
      title: title,
      disc: discNo,
      track: trackNo,
      durationMs: durationMs,
      kind: kind);

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim();

  static String computeStableId({
    required String artist,
    required String album,
    required String title,
    int? disc,
    int? track,
    int? durationMs,
    required MediaKind kind,
  }) {
    // Duration rounded to 2 s absorbs encoder padding differences.
    final dur = durationMs == null ? '' : '${(durationMs / 2000).round()}';
    final key = [kind.name, _norm(artist), _norm(album), _norm(title), disc ?? 1, track ?? '', dur].join('|');
    return 't_${sha1.convert(utf8.encode(key)).toString().substring(0, 20)}';
  }

  /// Artist used for album grouping: album artist, else track artist.
  String get groupArtist => albumArtist.isNotEmpty ? albumArtist : (compilation ? 'Various Artists' : artist);
  String get displayGenre => genre.isEmpty ? 'Unknown Genre' : genre;
  bool get isVideo => kind == MediaKind.video;

  /// Session-only sources (web blobs) cannot survive an app restart.
  bool get isPersistable => !uri.startsWith('blob:') && !uri.startsWith('data:');

  String get displayArtist => artist.isEmpty ? 'Unknown Artist' : artist;
  String get displayAlbum => album.isEmpty ? 'Unknown Album' : album;

  /// Builds a track from a bare file name using "Artist - Title" heuristics.
  factory Track.fromName(String uri, MediaKind kind, {String? name}) {
    final base = p.basenameWithoutExtension(
        Uri.decodeComponent((name ?? uri).split('/').last));
    var title = base.replaceAll('_', ' ').trim();
    // Strip leading track numbers such as "01. ", "07 - " or "3) ".
    int? trackNo;
    final numbered = RegExp(r'^(\d{1,3})\s*[.\-)]\s*').firstMatch(title);
    if (numbered != null && numbered.end < title.length) {
      trackNo = int.tryParse(numbered.group(1)!);
      title = title.substring(numbered.end);
    }
    var artist = '';
    final dash = title.indexOf(' - ');
    if (kind == MediaKind.audio && dash > 0) {
      artist = title.substring(0, dash).trim();
      title = title.substring(dash + 3).trim();
    }
    return Track(
      uri: uri,
      title: title.isEmpty ? base : title,
      artist: artist,
      kind: kind,
      trackNo: trackNo,
    );
  }

  Track copyWith({
    String? uri,
    String? title,
    String? artist,
    String? album,
    int? durationMs,
    int? trackNo,
    String? albumArtist,
    String? genre,
    int? discNo,
    int? year,
    bool? compilation,
    int? addedAt,
  }) =>
      Track(
        uri: uri ?? this.uri,
        title: title ?? this.title,
        artist: artist ?? this.artist,
        album: album ?? this.album,
        kind: kind,
        durationMs: durationMs ?? this.durationMs,
        trackNo: trackNo ?? this.trackNo,
        albumArtist: albumArtist ?? this.albumArtist,
        genre: genre ?? this.genre,
        discNo: discNo ?? this.discNo,
        year: year ?? this.year,
        compilation: compilation ?? this.compilation,
        addedAt: addedAt ?? this.addedAt,
      );

  /// Multi-disc aware album order: disc, then track number, then title.
  static int albumOrder(Track a, Track b) {
    final d = (a.discNo ?? 1).compareTo(b.discNo ?? 1);
    if (d != 0) return d;
    final n = (a.trackNo ?? 9999).compareTo(b.trackNo ?? 9999);
    if (n != 0) return n;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  /// Lower-cased haystack for search.
  late final String searchText = '$title $artist $album $albumArtist $genre'.toLowerCase();

  Map<String, Object?> toJson() => {
        'u': uri,
        't': title,
        'a': artist,
        'l': album,
        'k': kind.index,
        if (durationMs != null) 'd': durationMs,
        if (trackNo != null) 'n': trackNo,
        'at': addedAt,
        if (albumArtist.isNotEmpty) 'aa': albumArtist,
        if (genre.isNotEmpty) 'g': genre,
        if (discNo != null) 'dn': discNo,
        if (year != null) 'y': year,
        if (compilation) 'c': true,
      };

  static Track? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final uri = raw['u'];
    final title = raw['t'];
    final k = raw['k'];
    if (uri is! String || title is! String || k is! int || k < 0 || k >= MediaKind.values.length) {
      return null;
    }
    return Track(
      uri: uri,
      title: title,
      artist: raw['a'] is String ? raw['a'] as String : '',
      album: raw['l'] is String ? raw['l'] as String : '',
      kind: MediaKind.values[k],
      durationMs: raw['d'] is int ? raw['d'] as int : null,
      trackNo: raw['n'] is int ? raw['n'] as int : null,
      addedAt: raw['at'] is int ? raw['at'] as int : null,
      // v1.1 fields: absent in older stores, so every one is optional.
      albumArtist: raw['aa'] is String ? raw['aa'] as String : '',
      genre: raw['g'] is String ? raw['g'] as String : '',
      discNo: raw['dn'] is int ? raw['dn'] as int : null,
      year: raw['y'] is int ? raw['y'] as int : null,
      compilation: raw['c'] == true,
    );
  }

  @override
  bool operator ==(Object other) => other is Track && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;
}
