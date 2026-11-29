import '../audiobooks/book_store.dart';
import '../library/library_controller.dart';
import '../library/playlist_store.dart';
import '../library/track.dart';

/// What a spoken request resolved to. Built only from the user's own
/// library; nothing is sent anywhere.
enum VoiceKind { resume, shuffleAll, song, album, artist, playlist, audiobook, genre, notFound }

class VoiceResolution {
  VoiceResolution(this.kind, {this.tracks = const [], this.label = '', this.bookKey, this.note = ''});
  final VoiceKind kind;
  final List<Track> tracks;
  final String label;
  final String? bookKey;

  /// Extra explanation, e.g. "3 other songs match".
  final String note;

  String get message => switch (kind) {
        VoiceKind.resume => 'Resuming',
        VoiceKind.shuffleAll => 'Shuffling all songs',
        VoiceKind.notFound => 'Couldn\'t find "$label" in your library',
        VoiceKind.audiobook => 'Resuming the audiobook "$label"',
        _ => 'Playing ${kind.name} "$label"${note.isEmpty ? '' : ' ($note)'}',
      };
}

/// Resolves assistant requests ("play the album Night Drive", "play
/// audiobook The Lighthouse Keeper", "play Nova") against the library.
///
/// Order when the request does not say what it is: playlist, album,
/// artist, audiobook, song, genre — exact name beats "starts with" beats
/// "contains". Android assistants may also pass a "focus" hint
/// (artist/album/playlist/title/genre), which wins.
class VoiceResolver {
  VoiceResolver({required this.library, required this.playlists, required this.books});
  final LibraryController library;
  final PlaylistStore playlists;
  final BookStore books;

  static String norm(String s) {
    const from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyy';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim();
  }

  /// [focus]: optional hint such as 'album', 'artist', 'playlist', 'title',
  /// 'genre' or 'audiobook'.
  VoiceResolution resolve(String rawQuery, {String? focus}) {
    var q = norm(rawQuery);
    for (final p in const ['play ', 'listen to ', 'put on ', 'start ']) {
      if (q.startsWith(p)) q = q.substring(p.length);
    }
    q = q.replaceAll(RegExp(r'\s+(on|in|with|using)\s+retro\s*wheel$'), '').trim();
    String? hint = focus;
    const hints = {
      'the playlist ': 'playlist', 'playlist ': 'playlist', 'my playlist ': 'playlist',
      'the album ': 'album', 'album ': 'album',
      'the audiobook ': 'audiobook', 'audiobook ': 'audiobook', 'the book ': 'audiobook', 'book ': 'audiobook',
      'songs by ': 'artist', 'music by ': 'artist', 'artist ': 'artist', 'the artist ': 'artist',
      'the song ': 'title', 'song ': 'title', 'genre ': 'genre',
    };
    for (final e in hints.entries) {
      if (q.startsWith(e.key)) {
        hint ??= e.value;
        q = q.substring(e.key.length).trim();
        break;
      }
    }
    if (q.isEmpty || q == 'music' || q == 'something') {
      return VoiceResolution(q.isEmpty && hint == null ? VoiceKind.resume : VoiceKind.shuffleAll, tracks: library.songs, label: 'all songs');
    }
    if (q == 'shuffle' || q == 'everything' || q == 'all songs' || q == 'my music') {
      return VoiceResolution(VoiceKind.shuffleAll, tracks: library.songs, label: 'all songs');
    }

    int score(String name) {
      final n = norm(name);
      if (n == q) return 3;
      if (n.startsWith(q)) return 2;
      if (n.contains(q) || (q.length >= 4 && q.contains(n) && n.length >= 4)) return 1;
      return 0;
    }

    final candidates = <(VoiceKind, int, String, List<Track>, String?)>[];
    void add(VoiceKind k, String name, List<Track> tracks, [String? bookKey]) {
      final s = score(name);
      if (s > 0 && tracks.isNotEmpty) candidates.add((k, s, name, tracks, bookKey));
    }

    final want = switch (hint) {
      'playlist' => {VoiceKind.playlist},
      'album' => {VoiceKind.album},
      'artist' => {VoiceKind.artist},
      'audiobook' => {VoiceKind.audiobook},
      'title' => {VoiceKind.song},
      'genre' => {VoiceKind.genre},
      _ => VoiceKind.values.toSet(),
    };
    if (want.contains(VoiceKind.playlist)) {
      for (final p in playlists.playlists) {
        add(VoiceKind.playlist, p.name, playlists.resolve(p.id).playable);
      }
    }
    if (want.contains(VoiceKind.album)) library.albums.forEach((name, t) => add(VoiceKind.album, name, t));
    if (want.contains(VoiceKind.artist)) library.artists.forEach((name, t) => add(VoiceKind.artist, name, t));
    if (want.contains(VoiceKind.audiobook)) {
      for (final b in books.books(ContentType.audiobook)) {
        add(VoiceKind.audiobook, b.title, b.tracks, b.key);
      }
    }
    if (want.contains(VoiceKind.song)) {
      for (final t in library.songs) {
        add(VoiceKind.song, t.title, [t]);
      }
    }
    if (want.contains(VoiceKind.genre)) library.genres.forEach((name, t) => add(VoiceKind.genre, name, t));

    if (candidates.isEmpty) return VoiceResolution(VoiceKind.notFound, label: rawQuery.trim());
    const order = [VoiceKind.playlist, VoiceKind.album, VoiceKind.artist, VoiceKind.audiobook, VoiceKind.song, VoiceKind.genre];
    candidates.sort((a, b) {
      final s = b.$2.compareTo(a.$2);
      if (s != 0) return s;
      final o = order.indexOf(a.$1).compareTo(order.indexOf(b.$1));
      if (o != 0) return o;
      return a.$3.length.compareTo(b.$3.length); // closest (shortest) name
    });
    final best = candidates.first;
    final others = candidates.where((c) => c.$2 == best.$2 && c != best).length;
    return VoiceResolution(best.$1,
        tracks: best.$4, label: best.$3, bookKey: best.$5, note: others == 0 ? '' : '$others other match${others == 1 ? '' : 'es'}');
  }
}
