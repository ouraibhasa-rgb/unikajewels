import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../library/library_controller.dart' show ContentType, LibraryController;
import '../audiobooks/book_store.dart';
import 'book_pages.dart' show bookPage;
import 'player_modes.dart' show routeOf, CompactPlayerPage, DimPlayerPage;
import '../library/lyrics.dart';
import '../library/lyrics_service.dart';
import '../library/playlist_store.dart';
import '../library/track.dart';
import '../nav/nav.dart';
import '../player/playback_controller.dart';
import 'devices_pages.dart' show playOnMenu;
import 'insights_pages.dart' show feedbackEntries, moodMenu;
import '../devices/device_api.dart';
import 'menus.dart';
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';
import 'preset_pages.dart' show musicPresetsMenu;

// =========================================================== track options

/// Long-press menu for any song (lists, search, Now Playing).
MenuPage trackOptions(Track t, {List<Track>? context, int? index}) => MenuPage(t.title, (s) => [
      MenuEntry('Play Next', icon: Icons.playlist_play_rounded, onSelect: () {
        s.playback.playNext([t]);
        s.nav.back();
        s.nav.toast('Plays next: ${t.title}');
      }),
      MenuEntry('Add to Up Next', icon: Icons.queue_music_rounded, onSelect: () {
        s.playback.addToQueue([t]);
        s.nav.back();
        s.nav.toast('Added to Up Next');
      }),
      MenuEntry('Add to Playlist…', icon: Icons.playlist_add_rounded, chevron: true, onSelect: () => s.nav.push(addToPlaylistMenu([t]))),
      MenuEntry(s.library.isFavorite(t) ? 'Remove from Favorites' : 'Add to Favorites',
          icon: s.library.isFavorite(t) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          onSelect: () => s.library.toggleFavorite(t)),
      if (!t.isVideo && t.album.isNotEmpty)
        MenuEntry('Go to Album', chevron: true, onSelect: () => s.nav.push(trackList(t.displayAlbum, (s) => s.library.albums[t.displayAlbum] ?? const []))),
      if (!t.isVideo && t.artist.isNotEmpty)
        MenuEntry('Go to Artist', chevron: true, onSelect: () => s.nav.push(trackList(t.displayArtist, (s) => s.library.artists[t.displayArtist] ?? const []))),
      MenuEntry('Lyrics', chevron: true, onSelect: () => s.nav.push(LyricsPage(t))),
      if (!t.isVideo) MenuEntry('Add Lyrics…', chevron: true, onSelect: () => s.nav.push(addLyricsMenu(t))),
      ...feedbackEntries(s, t),
      MenuEntry('Info', chevron: true, onSelect: () => s.nav.push(trackInfo(t, s))),
    ]);

/// Options for a group of tracks (album, artist, genre, playlist).
MenuPage groupOptions(String name, List<Track> Function(AppServices) tracks) => MenuPage(name, (s) {
      final list = tracks(s);
      return [
        MenuEntry('Play', onSelect: () => playFrom(s, list, 0)),
        MenuEntry('Shuffle', onSelect: () => playFrom(s, list, 0, shuffle: true)),
        MenuEntry('Play Next', onSelect: () {
          s.playback.playNext(list);
          s.nav.back();
          s.nav.toast('${list.length} songs play next');
        }),
        MenuEntry('Add to Up Next', onSelect: () {
          s.playback.addToQueue(list);
          s.nav.back();
          s.nav.toast('Added ${list.length} songs');
        }),
        MenuEntry('Add to Playlist…', chevron: true, onSelect: () => s.nav.push(addToPlaylistMenu(list))),
        if (list.isNotEmpty && !list.first.isVideo) ...[
          MenuEntry('Move to Audiobooks', onSelect: () {
            s.library.setContentType(list.first, ContentType.audiobook);
            s.nav.popToRoot();
            s.nav.toast('"$name" is now in Audiobooks (kept out of music shuffle and mixes)');
          }),
          MenuEntry('Move to Podcasts', onSelect: () {
            s.library.setContentType(list.first, ContentType.podcast);
            s.nav.popToRoot();
            s.nav.toast('"$name" is now in Podcasts');
          }),
        ],
      ];
    });

TextPage trackInfo(Track t, [AppServices? s]) => TextPage('Info', [
      if (s?.maybe<DeviceApi>() != null) 'Source: ${s!.get<DeviceApi>().sourceLabel(t)}',
      'Title: ${t.title}',
      if (!t.isVideo) 'Artist: ${t.displayArtist}',
      if (t.albumArtist.isNotEmpty) 'Album artist: ${t.albumArtist}',
      if (!t.isVideo) 'Album: ${t.displayAlbum}',
      if (t.discNo != null) 'Disc: ${t.discNo}',
      if (t.trackNo != null) 'Track: ${t.trackNo}',
      if (t.genre.isNotEmpty) 'Genre: ${t.genre}',
      if (t.year != null) 'Year: ${t.year}',
      if (t.durationMs != null) 'Length: ${(t.durationMs! / 1000).round()} s',
      'Stable id: ${t.stableId}',
    ]);

// ================================================================ search

class SearchPage extends MenuPage {
  SearchPage() : super('Search', (s) => const []);
  String query = '';

  @override
  List<MenuEntry> get entries {
    final s = services;
    final hits = s.library.search(query);
    if (query.trim().isEmpty) return const [];
    if (hits.isEmpty) return const [MenuEntry('No matches')];
    return [
      for (var i = 0; i < hits.length; i++)
        MenuEntry(hits[i].title,
            detail: hits[i].isVideo ? 'Video' : hits[i].displayArtist,
            onSelect: () => playFrom(s, hits, i),
            onLong: () => s.nav.push(trackOptions(hits[i]))),
    ];
  }

  @override
  String get emptyHint => 'Type to search songs, artists, albums and genres';

  @override
  Widget Function(BuildContext)? get header => (context) => FieldHeader(
        hint: 'Search library',
        autofocus: true,
        initial: query,
        onChanged: (v) {
          query = v;
          selected = 0;
          nav.refresh();
        },
        onSubmitted: (_) => nav.center(),
      );
}

// ============================================================= playlists

MenuPage playlistsMenu() => MenuPage('Playlists', (s) => [
      MenuEntry('Create Playlist', icon: Icons.add_rounded, chevron: true, onSelect: () => s.nav.push(CreatePlaylistPage())),
      for (final p in s.playlists.playlists)
        MenuEntry(p.name,
            detail: '${p.trackIds.length}',
            chevron: true,
            icon: p.kind.name == 'smart' ? Icons.auto_awesome_rounded : null,
            onSelect: () => s.nav.push(playlistPage(p.id)),
            onLong: () => s.nav.push(playlistManage(p.id))),
    ]);

MenuPage playlistPage(String id) => MenuPage('Playlist', (s) {
      final p = s.playlists.byId(id);
      if (p == null) return const [MenuEntry('This playlist was deleted')];
      final r = s.playlists.resolve(id);
      return [
        if (r.playable.isNotEmpty) MenuEntry('Play', icon: Icons.play_arrow_rounded, onSelect: () => playFrom(s, r.playable, 0)),
        if (r.playable.isNotEmpty) MenuEntry('Shuffle', icon: Icons.shuffle_rounded, onSelect: () => playFrom(s, r.playable, 0, shuffle: true)),
        MenuEntry('Add Songs…', icon: Icons.add_rounded, chevron: true, onSelect: () => s.nav.push(TrackPickerPage(id))),
        MenuEntry('Edit…', icon: Icons.edit_rounded, chevron: true, onSelect: () => s.nav.push(playlistManage(id))),
        for (var i = 0; i < r.playable.length; i++)
          MenuEntry(r.playable[i].title,
              detail: r.playable[i].displayArtist,
              onSelect: () => playFrom(s, r.playable, i),
              onLong: () => s.nav.push(playlistEntryOptions(id, i))),
        if (r.unavailable.isNotEmpty) MenuEntry('${r.unavailable.length} not on this device', icon: Icons.cloud_off_rounded),
      ];
    }, emptyHint: 'Empty playlist');

MenuPage playlistEntryOptions(String id, int index) => MenuPage('Song', (s) {
      final r = s.playlists.resolve(id);
      final n = r.playable.length;
      if (index >= n) return const [MenuEntry('Removed')];
      final t = r.playable[index];
      // Visible index → raw entry index (unavailable entries are interleaved).
      int raw() {
        final ids = s.playlists.byId(id)!.trackIds;
        var seen = -1;
        for (var k = 0; k < ids.length; k++) {
          if (s.library.byStableId(ids[k]) != null) seen++;
          if (seen == index) return k;
        }
        return -1;
      }

      return [
        MenuEntry('Move Up', icon: Icons.arrow_upward_rounded, onSelect: () {
          final k = raw();
          if (k > 0) s.playlists.move(id, k, k - 1);
          s.nav.back();
        }),
        MenuEntry('Move Down', icon: Icons.arrow_downward_rounded, onSelect: () {
          final k = raw();
          if (k >= 0) s.playlists.move(id, k, k + 1);
          s.nav.back();
        }),
        MenuEntry('Remove from Playlist', icon: Icons.remove_circle_outline_rounded, onSelect: () {
          s.playlists.removeAt(id, raw());
          s.nav.back();
          s.nav.toast('Removed (file kept)');
        }),
        MenuEntry('Song Options…', chevron: true, onSelect: () => s.nav.push(trackOptions(t))),
      ];
    });

MenuPage playlistManage(String id) => MenuPage('Edit Playlist', (s) {
      final p = s.playlists.byId(id);
      if (p == null) return const [MenuEntry('Deleted')];
      return [
        MenuEntry('Rename / Describe…', chevron: true, onSelect: () => s.nav.push(CreatePlaylistPage(editId: id))),
        MenuEntry('Duplicate', onSelect: () {
          s.playlists.duplicate(id);
          s.nav.toast('Duplicated');
        }),
        MenuEntry('Export (.m3u)', onSelect: () => s.run(() async {
              final text = s.playlists.exportM3u(id);
              final saved = await FilePicker.saveFile(
                  dialogTitle: 'Export playlist',
                  fileName: '${p.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.m3u',
                  bytes: Uint8List.fromList(utf8.encode(text)),
                  mimeType: 'audio/x-mpegurl');
              return saved == null ? 'Export cancelled' : 'Exported';
            })),
        MenuEntry('Delete Playlist…', chevron: true, onSelect: () => s.nav.push(MenuPage('Delete "${p.name}"?', (s) => [
              MenuEntry('Cancel', onSelect: s.nav.back),
              MenuEntry('Delete Playlist (songs stay in library)', onSelect: () {
                s.playlists.delete(id);
                s.nav.popToRoot();
                s.nav.push(playlistsMenu());
                s.nav.toast('Playlist deleted');
              }),
            ]))),
      ];
    });

/// Add [tracks] to an existing or new playlist, with duplicate choice.
MenuPage addToPlaylistMenu(List<Track> tracks) => MenuPage('Add to Playlist', (s) => [
      MenuEntry('New Playlist…', icon: Icons.add_rounded, chevron: true, onSelect: () => s.nav.push(CreatePlaylistPage(initialTracks: tracks))),
      for (final p in s.playlists.manual)
        MenuEntry(p.name, detail: '${p.trackIds.length}', onSelect: () {
          final dups = s.playlists.duplicatesIn(p.id, tracks);
          if (dups == 0) {
            final r = s.playlists.addTracks(p.id, tracks);
            s.nav.back();
            s.nav.toast('Added ${r.added} to ${p.name}');
            return;
          }
          s.nav.push(MenuPage('$dups already in ${p.name}', (s) => [
                MenuEntry('Skip Duplicates', onSelect: () {
                  final r = s.playlists.addTracks(p.id, tracks);
                  s.nav.back();
                  s.nav.back();
                  s.nav.toast('Added ${r.added}, skipped ${r.duplicates}');
                }),
                MenuEntry('Add Anyway', onSelect: () {
                  final r = s.playlists.addTracks(p.id, tracks, duplicates: DuplicatePolicy.keep);
                  s.nav.back();
                  s.nav.back();
                  s.nav.toast('Added ${r.added}');
                }),
                MenuEntry('Cancel', onSelect: s.nav.back),
              ]));
        }),
    ]);

/// Name / description / cover form for creating or editing a playlist.
class CreatePlaylistPage extends MenuPage with IdleExempt {
  CreatePlaylistPage({this.editId, this.initialTracks = const []}) : super('New Playlist', (s) => const []);

  final String? editId;
  final List<Track> initialTracks;
  String? name;
  String? description;
  String? cover;

  @override
  String get title => editId == null ? 'New Playlist' : 'Edit Playlist';

  void _init() {
    if (name != null) return;
    final p = editId == null ? null : services.playlists.byId(editId!);
    name = p?.name ?? '';
    description = p?.description ?? '';
    cover = p?.cover;
  }

  @override
  List<MenuEntry> get entries {
    _init();
    final s = services;
    return [
      MenuEntry(cover == null ? 'Choose Cover Image (optional)' : 'Cover: chosen', icon: Icons.image_outlined, onSelect: () async {
        final f = await FilePicker.pickFile(type: FileType.image);
        if (f != null) {
          cover = f.path ?? f.uri.toString();
          nav.refresh();
        }
      }),
      if (editId == null) ...[
        MenuEntry(initialTracks.isEmpty ? 'Create Empty Playlist' : 'Create with ${initialTracks.length} songs', icon: Icons.check_rounded, onSelect: () {
          final id = s.playlists.create(name!, description: description!, cover: cover, tracks: initialTracks);
          s.nav.back();
          if (initialTracks.isNotEmpty) s.nav.back();
          s.nav.push(playlistPage(id));
          s.nav.toast('Playlist created');
        }),
        if (initialTracks.isEmpty)
          MenuEntry('Create and Add Songs…', icon: Icons.playlist_add_rounded, chevron: true, onSelect: () {
            final id = s.playlists.create(name!, description: description!, cover: cover);
            s.nav.back();
            s.nav.push(playlistPage(id));
            s.nav.push(TrackPickerPage(id));
          }),
      ] else
        MenuEntry('Save', icon: Icons.check_rounded, onSelect: () {
          s.playlists.rename(editId!, name!.trim().isEmpty ? 'Untitled Playlist' : name!);
          s.playlists.describe(editId!, description: description, cover: cover);
          s.nav.back();
          s.nav.toast('Saved');
        }),
      MenuEntry('Cancel', onSelect: s.nav.back),
    ];
  }

  @override
  Widget Function(BuildContext)? get header => (context) {
        _init();
        return Column(mainAxisSize: MainAxisSize.min, children: [
          FieldHeader(label: 'Name', hint: 'My playlist', initial: name!, autofocus: editId == null, onChanged: (v) => name = v),
          FieldHeader(label: 'Description (optional)', hint: '', initial: description!, onChanged: (v) => description = v),
        ]);
      };
}

/// Multi-select picker with search; Songs, Albums and Artists.
class TrackPickerPage extends MenuPage with IdleExempt {
  TrackPickerPage(this.playlistId) : super('Add Songs', (s) => const []);
  final String playlistId;
  String query = '';
  String mode = 'songs'; // songs | albums | artists
  final Set<String> picked = {}; // stable ids, insertion ordered

  @override
  List<MenuEntry> get entries {
    final s = services;
    final lib = s.library;
    List<Track> pickedTracks() => [for (final id in picked) lib.byStableId(id)].whereType<Track>().toList();
    final out = <MenuEntry>[
      MenuEntry('Add ${picked.length} Selected', icon: Icons.check_rounded, onSelect: () {
        final tracks = pickedTracks();
        if (tracks.isEmpty) {
          s.nav.toast('Nothing selected');
          return;
        }
        final dups = s.playlists.duplicatesIn(playlistId, tracks);
        final r = s.playlists.addTracks(playlistId, tracks);
        s.nav.back();
        s.nav.toast('Added ${r.added}${dups > 0 ? ' · skipped $dups duplicates' : ''}');
      }),
      MenuEntry('Showing: ${mode[0].toUpperCase()}${mode.substring(1)}', detail: 'change', onSelect: () {
        mode = mode == 'songs' ? 'albums' : mode == 'albums' ? 'artists' : 'songs';
        selected = 1;
      }),
    ];
    final q = query.toLowerCase().trim();
    if (mode == 'songs') {
      final list = q.isEmpty ? lib.songs : lib.search(q, includeVideos: false);
      for (final t in list) {
        out.add(MenuEntry(t.title, detail: t.displayArtist, checked: picked.contains(t.stableId), onSelect: () {
          picked.contains(t.stableId) ? picked.remove(t.stableId) : picked.add(t.stableId);
        }));
      }
    } else {
      final groups = mode == 'albums' ? lib.albums : lib.artists;
      for (final e in groups.entries.where((e) => q.isEmpty || e.key.toLowerCase().contains(q))) {
        final ids = e.value.map((t) => t.stableId).toList();
        final all = ids.every(picked.contains);
        out.add(MenuEntry(e.key, detail: '${e.value.length}', checked: all, onSelect: () {
          all ? picked.removeAll(ids) : picked.addAll(ids);
        }));
      }
    }
    return out;
  }

  @override
  Widget Function(BuildContext)? get header => (context) => FieldHeader(
        hint: 'Search to filter',
        initial: query,
        onChanged: (v) {
          query = v;
          selected = 0;
          nav.refresh();
        },
      );
}

// ================================================================ queue

MenuPage queueMenu() => MenuPage('Up Next', (s) {
      final pb = s.playback;
      if (!pb.hasMedia) return const [];
      return [
        for (var i = 0; i < pb.queue.length; i++)
          MenuEntry(pb.queue[i].title,
              icon: i == pb.index ? Icons.volume_up_rounded : null,
              detail: i == pb.index ? 'playing' : (i < pb.index ? 'played' : null),
              onSelect: () => pb.jumpTo(i),
              onLong: i == pb.index ? null : () => s.nav.push(queueItemOptions(i))),
      ];
    }, emptyHint: 'Nothing queued');

MenuPage queueItemOptions(int i) => MenuPage('Up Next', (s) {
      final pb = s.playback;
      if (i >= pb.queue.length) return const [MenuEntry('Gone')];
      return [
        MenuEntry('Play Now', onSelect: () {
          pb.jumpTo(i);
          s.nav.back();
        }),
        MenuEntry('Move Up', icon: Icons.arrow_upward_rounded, onSelect: () {
          pb.moveInQueue(i, i - 1);
          s.nav.back();
        }),
        MenuEntry('Move Down', icon: Icons.arrow_downward_rounded, onSelect: () {
          pb.moveInQueue(i, i + 1);
          s.nav.back();
        }),
        MenuEntry('Play After Current', onSelect: () {
          pb.moveInQueue(i, i > pb.index ? pb.index + 1 : pb.index);
          s.nav.back();
        }),
        MenuEntry('Remove from Up Next', onSelect: () {
          pb.removeFromQueue(i);
          s.nav.back();
        }),
      ];
    });

// ========================================================== now playing

MenuPage nowPlayingOptions() => MenuPage('Now Playing', (s) {
      final t = s.playback.current;
      if (t == null) return const [MenuEntry('Nothing playing')];
      final route = routeOf(s, t);
      final book = s.library.isSpoken(t) ? s.get<BookStore>().bookByKey(LibraryController.albumKey(t)) : null;
      return [
        MenuEntry('Plays on: ${route.plays}', detail: 'from ${route.stored}'),
        if (book != null) MenuEntry('Book: ${book.title}', chevron: true, onSelect: () => s.nav.push(bookPage(book.key))),
        MenuEntry('Mini Player', icon: Icons.smartphone_rounded, chevron: true, onSelect: () => s.nav.push(CompactPlayerPage())),
        MenuEntry('Dim Music Screen', icon: Icons.brightness_2_outlined, chevron: true, onSelect: () => s.nav.push(DimPlayerPage())),
        MenuEntry(s.library.isFavorite(t) ? 'Remove from Favorites' : 'Add to Favorites',
            icon: s.library.isFavorite(t) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            onSelect: () {
              s.library.toggleFavorite(t);
              s.nav.back();
              s.nav.toast(s.library.isFavorite(t) ? 'Added to Favorites' : 'Removed from Favorites');
            }),
        MenuEntry('Add to Playlist…', icon: Icons.playlist_add_rounded, chevron: true, onSelect: () => s.nav.push(addToPlaylistMenu([t]))),
        MenuEntry('Up Next', icon: Icons.queue_music_rounded, chevron: true, onSelect: () => s.nav.push(queueMenu())),
        MenuEntry('Lyrics', icon: Icons.lyrics_outlined, chevron: true, onSelect: () => s.nav.push(LyricsPage(t))),
        MenuEntry('Add Lyrics…', icon: Icons.post_add_rounded, chevron: true, onSelect: () => s.nav.push(addLyricsMenu(t))),
        MenuEntry('Sleep Timer', icon: Icons.bedtime_outlined, chevron: true,
            detail: _sleepLabel(s.playback.sleepTimer), onSelect: () => s.nav.push(sleepMenu())),
        MenuEntry('Play On…', icon: Icons.cast_rounded, chevron: true, onSelect: () => s.nav.push(playOnMenu())),
        MenuEntry('Mood or Activity…', icon: Icons.mood_rounded, chevron: true, onSelect: () => s.nav.push(moodMenu())),
        MenuEntry('Song Options…', chevron: true, onSelect: () => s.nav.push(trackOptions(t))),
      ];
    });

String? _sleepLabel(SleepTimerState st) {
  if (st.endOfTrack) return 'end of song';
  if (st.endsAt == null) return null;
  final m = st.endsAt!.difference(DateTime.now()).inMinutes + 1;
  return '$m min';
}

MenuPage sleepMenu() => MenuPage('Sleep Timer', (s) {
      final pb = s.playback;
      final st = pb.sleepTimer;
      MenuEntry opt(String label, Duration d) => MenuEntry(label, onSelect: () {
            pb.setSleepTimer(d);
            s.nav.back();
            s.nav.toast('Sleep in $label');
          });
      return [
        MenuEntry('Off', checked: !st.active, onSelect: () {
          pb.setSleepTimer(null);
          s.nav.back();
        }),
        opt('15 minutes', const Duration(minutes: 15)),
        opt('30 minutes', const Duration(minutes: 30)),
        opt('45 minutes', const Duration(minutes: 45)),
        opt('1 hour', const Duration(hours: 1)),
        opt('90 minutes', const Duration(minutes: 90)),
        MenuEntry('End of Current Song', checked: st.endOfTrack, onSelect: () {
          pb.setSleepTimer(null, endOfTrack: true);
          s.nav.back();
        }),
      ];
    });

// ================================================================ lyrics

class LyricsPage extends WheelPage with IdleExempt {
  LyricsPage(this.track);
  final Track track;
  Lyrics? lyrics;
  bool loaded = false;
  final ScrollController scroll = ScrollController();

  @override
  String get title => 'Lyrics';

  Future<void> _load() async {
    loaded = true;
    lyrics = await services.get<LyricsService>().load(track);
    nav.refresh();
  }

  /// Reload after lyrics were added or removed elsewhere.
  void reload() {
    loaded = false;
    lyrics = null;
  }

  @override
  void onRotate(int steps) {
    if (scroll.hasClients) {
      scroll.jumpTo((scroll.offset + steps * 28).clamp(0, scroll.position.maxScrollExtent));
    }
  }

  /// Center: lyrics options (add from file, paste, find online, remove).
  @override
  void onCenter() => nav.push(addLyricsMenu(track, onChanged: reload));

  @override
  Widget build(BuildContext context) {
    if (!loaded) scheduleMicrotask(_load);
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final l = lyrics;
    if (l == null || l.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(loaded ? 'No lyrics for this song yet.\nPress center to add lyrics from a file, paste them, or find them online.' : 'Loading…',
              textAlign: TextAlign.center, style: TextStyle(color: t.screenText.withValues(alpha: 0.75))),
        ),
      );
    }
    final isCurrent = s.playback.current == track;
    return ValueListenableBuilder<Duration>(
      valueListenable: s.playback.position,
      builder: (context, pos, _) {
        final active = isCurrent ? l.activeIndex(pos) : -1;
        if (active >= 0 && scroll.hasClients && !s.settings.reduceMotion) {
          final target = (active * 30.0 - 60).clamp(0.0, scroll.position.maxScrollExtent);
          if ((scroll.offset - target).abs() > 4) {
            scroll.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
          }
        }
        return ListView.builder(
          controller: scroll,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          itemCount: l.lines.length + 1,
          itemBuilder: (context, i) {
            if (i == l.lines.length) {
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('Source: ${l.source}${l.timed ? ' · timed' : ''}',
                    style: TextStyle(color: t.screenText.withValues(alpha: 0.5), fontSize: 11)),
              );
            }
            final on = i == active;
            return SizedBox(
              height: 30,
              child: Text(l.lines[i].text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: on ? t.accent : t.screenText.withValues(alpha: l.timed ? 0.6 : 0.9),
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 15,
                  )),
            );
          },
        );
      },
    );
  }
}

// ======================================================== add lyrics

MenuPage addLyricsMenu(Track t, {VoidCallback? onChanged}) => MenuPage('Add Lyrics', (s) {
      final ls = s.get<LyricsService>();
      void done(String m) {
        onChanged?.call();
        s.nav.toast(m);
        s.nav.refresh();
      }

      return [
        MenuEntry('Import .lrc or .txt File…', icon: Icons.file_open_outlined, onSelect: () => s.run(() async {
              final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['lrc', 'txt']);
              if (f == null) return 'Cancelled';
              final bytes = await f.readAsBytes();
              if (bytes.length > LyricsService.maxBytes) return 'File too large (max 256 KB)';
              final m = await ls.save(t, utf8.decode(bytes, allowMalformed: true), source: 'file ${f.name}');
              onChanged?.call();
              return m;
            })),
        MenuEntry('Paste Lyrics…', icon: Icons.content_paste_rounded, chevron: true, onSelect: () => s.nav.push(_PasteLyricsPage(t, onChanged))),
        if (ls.onlineEnabled)
          MenuEntry('Find Online (LRCLIB)', icon: Icons.travel_explore_rounded, onSelect: () => s.run(() async {
                final m = await ls.fetchOnline(t);
                onChanged?.call();
                return m;
              }))
        else
          MenuEntry('Find Lyrics Online', detail: 'Off', onSelect: () {
            ls.onlineEnabled = true;
            s.nav.refresh();
            s.nav.toast('On: song title, artist, album and length are sent to lrclib.net');
          }),
        if (ls.hasSaved(t))
          MenuEntry('Remove Added Lyrics', icon: Icons.delete_outline_rounded, onSelect: () async {
            await ls.remove(t);
            done('Removed (the song file is unchanged)');
          }),
        MenuEntry('Lyrics are saved on this device and linked to "${t.title}".'),
      ];
    });

class _PasteLyricsPage extends MenuPage {
  _PasteLyricsPage(this.track, this.onChanged) : super('Paste Lyrics', (s) => const []);
  final Track track;
  final VoidCallback? onChanged;
  String text = '';

  @override
  List<MenuEntry> get entries => [
        MenuEntry('Save Lyrics', icon: Icons.check_rounded, onSelect: () => services.run(() async {
              final m = await services.get<LyricsService>().save(track, text, source: 'pasted');
              onChanged?.call();
              nav.back();
              return m;
            })),
        MenuEntry('Cancel', onSelect: nav.back),
        const MenuEntry('Timed lyrics use [mm:ss.xx] at the start of each line.'),
      ];

  @override
  Widget Function(BuildContext)? get header => (c) {
        final th = AppScope.of(c).theme.theme;
        return Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            maxLines: 5,
            minLines: 3,
            autofocus: true,
            onChanged: (v) => text = v,
            style: TextStyle(color: th.screenText, fontSize: 13),
            decoration: const InputDecoration(isDense: true, labelText: 'Lyrics', border: OutlineInputBorder()),
          ),
        );
      };
}

// ======================================================= audio settings

MenuPage audioMenu() => MenuPage('Audio', (s) {
      final a = s.settings.audio;
      final sup = s.playback.audioSupport;
      String note(String k) => sup[k] == false ? ' (unsupported here)' : '';
      void set(AudioSettings n) {
        s.settings.setAudio(n);
        if (s.playback.hasMedia) s.playback.applyAudio(n);
      }

      return [
        MenuEntry('Gapless Playback${note('gapless')}', detail: a.gapless ? 'On' : 'Off', onSelect: () => set(a.copyWith(gapless: !a.gapless))),
        MenuEntry('Sound Check (ReplayGain)${note('replayGain')}', detail: a.replayGain, onSelect: () {
          const order = ['off', 'track', 'album'];
          set(a.copyWith(replayGain: order[(order.indexOf(a.replayGain) + 1) % 3]));
        }),
        // The Android libmpv build ships only the equalizer filter, so
        // dynamic normalization is not offered there (ReplayGain is).
        if (!(defaultTargetPlatform == TargetPlatform.android && !kIsWeb))
          MenuEntry('Volume Normalization${note('filters')}', detail: a.normalize ? 'On' : 'Off', onSelect: () => set(a.copyWith(normalize: !a.normalize))),
        MenuEntry('EQ & Sound Presets', chevron: true, onSelect: () => s.nav.push(musicPresetsMenu())),
        const MenuEntry('Crossfade', detail: 'not available'),
      ];
    });

// ======================================================== accessibility

MenuPage accessibilityMenu() => MenuPage('Accessibility', (s) {
      final st = s.settings;
      return [
        MenuEntry('Text Size', detail: '${(st.textScale * 100).round()}%', onSelect: () {
          const steps = [1.0, 1.15, 1.3, 1.5, 1.75, 2.0];
          final i = steps.indexWhere((v) => (v - st.textScale).abs() < 0.01);
          st.setTextScale(steps[(i + 1) % steps.length]);
        }),
        MenuEntry('Reduce Motion', detail: st.reduceMotion ? 'On' : 'Off', onSelect: () => st.setReduceMotion(!st.reduceMotion)),
        MenuEntry('Reduce Transparency', detail: st.reduceTransparency ? 'On' : 'Off', onSelect: () => st.setReduceTransparency(!st.reduceTransparency)),
        MenuEntry('High Contrast Theme', onSelect: () => s.theme.applyById('high_contrast')),
        MenuEntry('Clicker', detail: s.theme.clicker ? 'On' : 'Off', onSelect: () => s.theme.setClicker(!s.theme.clicker)),
        MenuEntry('Haptics', detail: s.theme.haptics ? 'On' : 'Off', onSelect: () => s.theme.setHaptics(!s.theme.haptics)),
      ];
    });
