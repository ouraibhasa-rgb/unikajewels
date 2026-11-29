import 'package:material_ui/material_ui.dart';

import '../audiobooks/book_store.dart';
import '../library/library_controller.dart' show ContentType;
import '../nav/nav.dart';
import 'menus.dart' show openNowPlaying;
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

BookStore _bs(AppServices s) => s.get<BookStore>();

String _clock(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}' : '$m:${s.toString().padLeft(2, '0')}';
}

MenuPage booksMenu(ContentType type) => MenuPage(type == ContentType.podcast ? 'Podcasts' : 'Audiobooks', (s) {
      final bs = _bs(s);
      final list = bs.books(type);
      return [
        for (final b in list) MenuEntry(b.title, detail: bs.statusOf(b), chevron: true, onSelect: () => s.nav.push(bookPage(b.key)), semanticHint: 'by ${b.author}'),
        if (list.isEmpty && type == ContentType.audiobook) ...[
          const MenuEntry('No audiobooks yet.'),
          const MenuEntry('Add DRM-free .m4b, .mp3 or other audio files with Transfer Music or Settings › Add Files. Files are treated as audiobooks if they are .m4b, tagged with the genre "Audiobook", in a folder named "Audiobooks", or moved here from an album (hold center › Move to Audiobooks).'),
          const MenuEntry('Copy-protected books (for example Audible .aa/.aax) are not supported.'),
        ],
        if (list.isEmpty && type == ContentType.podcast) ...[
          const MenuEntry('No podcast episodes yet.'),
          const MenuEntry('Episodes you add as files appear here (genre "Podcast", a folder named "Podcasts", or Move to Podcasts). Subscribing to RSS feeds is not available yet.'),
        ],
        MenuEntry('Audiobook Settings', chevron: true, onSelect: () => s.nav.push(bookSettingsMenu())),
      ];
    }, emptyHint: '');

MenuPage bookPage(String key) => MenuPage('Book', (s) {
      final bs = _bs(s);
      final b = bs.bookByKey(key);
      if (b == null) return const [MenuEntry('This book is no longer in the library')];
      final pr = bs.progressOf(key);
      final active = bs.activeKey == key;
      final t = bs.timeOf(b);
      return [
        MenuEntry(b.title, semanticHint: 'by ${b.author}'),
        MenuEntry(pr.finished ? 'Finished' : (pr.trackId == null ? 'Not started' : '${(t.fraction * 100).round()}% done'),
            detail: t.total == Duration.zero ? null : '${_clock(t.remaining)} left'),
        MenuEntry(pr.trackId == null || pr.finished ? 'Start' : 'Continue', icon: Icons.play_arrow_rounded, onSelect: () => s.run(() async {
              final m = await bs.resume(b);
              openNowPlaying(s);
              return m;
            })),
        MenuEntry('Chapters', chevron: true, detail: active && bs.chapters.length > 1 ? '${bs.chapters.length}' : '${b.tracks.length} files', onSelect: () => s.nav.push(chaptersMenu(key))),
        MenuEntry('Bookmarks', chevron: true, detail: '${pr.bookmarks.length}', onSelect: () => s.nav.push(bookmarksMenu(key))),
        if (active) MenuEntry('Add Bookmark…', icon: Icons.bookmark_add_outlined, chevron: true, onSelect: () => s.nav.push(_BookmarkNamePage(key))),
        if (active) ...[
          MenuEntry('Back ${bs.skipBackSec} s', icon: Icons.replay_rounded, onSelect: () => bs.skip(-bs.skipBackSec)),
          MenuEntry('Forward ${bs.skipForwardSec} s', icon: Icons.forward_rounded, onSelect: () => bs.skip(bs.skipForwardSec)),
        ],
        MenuEntry('Speed', detail: '${pr.speed.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')}×', chevron: true, onSelect: () => s.nav.push(speedMenu(key))),
        MenuEntry('Sleep Timer', chevron: true, onSelect: () => s.nav.push(bookSleepMenu())),
        MenuEntry(pr.finished ? 'Mark as Not Finished' : 'Mark as Finished', onSelect: () {
          bs.setFinished(b, !pr.finished);
          s.nav.refresh();
        }),
        MenuEntry('Move to Music', onSelect: () {
          s.library.setContentType(b.tracks.first, ContentType.music);
          s.nav.back();
          s.nav.toast('Moved to Music');
        }),
      ];
    });

MenuPage chaptersMenu(String key) => MenuPage('Chapters', (s) {
      final bs = _bs(s);
      final b = bs.bookByKey(key);
      if (b == null) return const [];
      final active = bs.activeKey == key;
      // Embedded chapters of the file that is playing (e.g. an M4B).
      if (active && bs.chapters.length > 1) {
        final cur = bs.currentChapter();
        return [
          for (var i = 0; i < bs.chapters.length; i++)
            MenuEntry(bs.chapters[i].title, detail: _clock(bs.chapters[i].start), icon: i == cur ? Icons.volume_up_rounded : null,
                onSelect: () => bs.goToChapter(i)),
        ];
      }
      return [
        if (!active && b.tracks.length == 1) const MenuEntry('Start the book to see its chapters.'),
        for (var i = 0; i < b.tracks.length; i++)
          MenuEntry(b.tracks[i].title, detail: b.tracks[i].durationMs == null ? null : _clock(Duration(milliseconds: b.tracks[i].durationMs!)),
              icon: s.playback.current == b.tracks[i] ? Icons.volume_up_rounded : null,
              onSelect: () => s.run(() async {
                    await bs.openBookmark(b, Bookmark('', b.tracks[i].stableId, 0, 0));
                    return 'Playing ${b.tracks[i].title}';
                  })),
      ];
    });

MenuPage bookmarksMenu(String key) => MenuPage('Bookmarks', (s) {
      final bs = _bs(s);
      final b = bs.bookByKey(key);
      if (b == null) return const [];
      final pr = bs.progressOf(key);
      return [
        if (pr.bookmarks.isEmpty) const MenuEntry('No bookmarks yet. While the book plays, choose Add Bookmark.'),
        for (final bm in pr.bookmarks)
          MenuEntry(bm.name, detail: _clock(Duration(milliseconds: bm.positionMs)),
              onSelect: () => s.run(() async {
                    await bs.openBookmark(b, bm);
                    return 'Playing from "${bm.name}"';
                  }),
              onLong: () => s.nav.push(MenuPage('Bookmark', (s) => [
                    MenuEntry(bm.name),
                    MenuEntry('Delete Bookmark', onSelect: () {
                      bs.deleteBookmark(b, bm);
                      s.nav.back();
                    }),
                  ])),
              semanticHint: 'Hold for options'),
      ];
    });

class _BookmarkNamePage extends MenuPage {
  _BookmarkNamePage(this.key) : super('Add Bookmark', (s) => const []);
  final String key;
  String name = '';
  @override
  List<MenuEntry> get entries => [
        MenuEntry('Save', onSelect: () {
          final bs = _bs(services);
          final b = bs.bookByKey(key);
          if (b != null) bs.addBookmark(b, name.isEmpty ? 'Bookmark at ${_clock(services.playback.position.value)}' : name);
          nav.back();
          nav.toast('Bookmarked');
        }),
        MenuEntry('Cancel', onSelect: nav.back),
      ];
  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(label: 'Bookmark name', hint: '', autofocus: true, onChanged: (v) => name = v);
}

MenuPage speedMenu(String key) => MenuPage('Speed', (s) {
      final bs = _bs(s);
      final b = bs.bookByKey(key);
      if (b == null) return const [];
      final cur = bs.progressOf(key).speed;
      return [
        for (final v in const [0.75, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0])
          MenuEntry('${v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')}×', checked: (cur - v).abs() < 0.001, onSelect: () => bs.setSpeed(b, v)),
        const MenuEntry('Voices keep their normal pitch at every speed.'),
      ];
    });

MenuPage bookSleepMenu() => MenuPage('Sleep Timer', (s) {
      final bs = _bs(s);
      return [
        for (final m in const [5, 15, 30, 45, 60])
          MenuEntry('$m minutes', onSelect: () {
            s.playback.setSleepTimer(Duration(minutes: m));
            s.nav.back();
            s.nav.toast('Stops in $m minutes');
          }),
        MenuEntry('End of Chapter', checked: bs.sleepAtChapterEnd || s.playback.sleepTimer.endOfTrack, onSelect: () {
          bs.sleepEndOfChapter();
          s.nav.back();
          s.nav.toast('Stops at the end of this chapter');
        }),
        MenuEntry('Off', onSelect: () {
          s.playback.setSleepTimer(null);
          bs.sleepAtChapterEnd = false;
          s.nav.back();
        }),
      ];
    });

MenuPage bookSettingsMenu() => MenuPage('Audiobook Settings', (s) {
      final bs = _bs(s);
      int next(int v, List<int> opts) => opts[(opts.indexOf(v) + 1) % opts.length];
      return [
        MenuEntry('Skip Back', detail: '${bs.skipBackSec} s', onSelect: () {
          bs.skipBackSec = next(bs.skipBackSec, const [5, 10, 15, 30, 60]);
          bs.save();
        }),
        MenuEntry('Skip Forward', detail: '${bs.skipForwardSec} s', onSelect: () {
          bs.skipForwardSec = next(bs.skipForwardSec, const [10, 15, 30, 45, 60]);
          bs.save();
        }),
        MenuEntry('Rewind When Resuming', detail: bs.rewindOnResumeSec == 0 ? 'Off' : '${bs.rewindOnResumeSec} s', onSelect: () {
          bs.rewindOnResumeSec = next(bs.rewindOnResumeSec, const [0, 5, 10, 30]);
          bs.save();
        }),
        MenuEntry('Include in Listening Insights', detail: bs.includeInInsights ? 'On' : 'Off', onSelect: () {
          bs.includeInInsights = !bs.includeInInsights;
          bs.save();
        }),
        MenuEntry('Use Music Presets for Spoken Audio', detail: bs.processSpoken ? 'On' : 'Off', onSelect: () => bs.setProcessSpoken(!bs.processSpoken)),
        MenuEntry('About Audiobooks', chevron: true, onSelect: () => s.nav.push(TextPage('About Audiobooks', const [
              'Supported: DRM-free audiobooks in formats RetroWheel plays, including M4B with embedded chapters (checked with the desktop engine) and books split into many files (ordered by disc, track number, then file name).',
              'Each book remembers where you stopped. Progress is saved every few seconds while playing and when you pause.',
              'Books are kept out of music shuffle, Songs, mixes and listening insights, and Music Presets/normalization are not applied to them unless you turn that on here.',
              'Not supported: copy-protected (DRM) books such as Audible .aa/.aax. There is no Audible integration.',
            ]))),
      ];
    });
