import 'package:path/path.dart' as p;

import '../core/media_formats.dart';

/// A playable item in the library (song or video).
class Track {
  Track({
    required this.uri,
    required this.title,
    required this.kind,
    this.artist = '',
    this.album = '',
    this.durationMs,
    this.trackNo,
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

  String get id => uri;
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

  Track copyWith({String? title, String? artist, String? album, int? durationMs, int? trackNo}) =>
      Track(
        uri: uri,
        title: title ?? this.title,
        artist: artist ?? this.artist,
        album: album ?? this.album,
        kind: kind,
        durationMs: durationMs ?? this.durationMs,
        trackNo: trackNo ?? this.trackNo,
        addedAt: addedAt,
      );

  Map<String, Object?> toJson() => {
        'u': uri,
        't': title,
        'a': artist,
        'l': album,
        'k': kind.index,
        if (durationMs != null) 'd': durationMs,
        if (trackNo != null) 'n': trackNo,
        'at': addedAt,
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
    );
  }

  @override
  bool operator ==(Object other) => other is Track && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;
}
