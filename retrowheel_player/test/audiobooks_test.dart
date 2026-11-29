import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/audio/sound_presets.dart';
import 'package:retrowheel/audiobooks/book_store.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/insights/insights_service.dart';
import 'package:retrowheel/library/library_controller.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/ui/pages/menu_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';
import 'ui_music_test.dart' show pumpApp, go, settle;

Track part(String file, int no, {String album = 'The Long Road', int min = 30, String genre = 'Audiobook'}) => Track(
    uri: '/books/$file', title: file, artist: 'A. Author', album: album, genre: genre, trackNo: no, durationMs: min * 60000, kind: MediaKind.audio);

List<Track> book() => [part('Part 10.mp3', 0), part('Part 2.mp3', 0), part('Part 1.mp3', 0)]; // untagged numbers: natural order by name

void main() {
  late Harness h;
  late BookStore bs;
  var now = DateTime(2026, 11, 29, 20);

  setUp(() async {
    now = DateTime(2026, 11, 29, 20);
    h = await makeHarness(tracks: [...sampleTracks(), ...book(), Track(uri: '/x/Story.m4b', title: 'Story', album: 'Single File Book', kind: MediaKind.audio, durationMs: 3600000)]);
    bs = BookStore(await SharedPreferences.getInstance(), h.services.library, h.services.playback, clock: () => now);
  });

  test('classification: m4b, genre, folder and user choice; DRM files are not playable', () {
    final lib = h.services.library;
    expect(lib.contentTypeOf(lib.all.firstWhere((t) => t.uri.endsWith('.m4b'))), ContentType.audiobook);
    expect(lib.contentTypeOf(part('x.mp3', 1, genre: 'Podcast')), ContentType.podcast);
    expect(lib.contentTypeOf(Track(uri: '/m/Audiobooks/a.mp3', title: 'a', kind: MediaKind.audio)), ContentType.audiobook);
    expect(lib.songs.any((t) => lib.isSpoken(t)), isFalse, reason: 'books stay out of Songs/shuffle/mixes');
    final song = lib.songs.first;
    lib.setContentType(song, ContentType.audiobook);
    expect(lib.songs.contains(song), isFalse);
    lib.setContentType(song, ContentType.music);
    expect(lib.songs.contains(song), isTrue);
    expect(MediaFormats.isDrm('Book.aax'), isTrue);
    expect(MediaFormats.kindOf('Book.aax'), isNull);
    expect(MediaFormats.kindOf('Book.m4p'), isNull);
  });

  test('multi-file books are ordered (Part 2 before Part 10) and timed', () {
    final b = bs.books(ContentType.audiobook).firstWhere((b) => b.title == 'The Long Road');
    expect(b.tracks.map((t) => t.title), ['Part 1.mp3', 'Part 2.mp3', 'Part 10.mp3']);
    expect(bs.timeOf(b).total, const Duration(minutes: 90));
    expect(bs.statusOf(b), 'new');
  });

  test('resume after the app is killed, with a short rewind; speed per book; music back at 1×', () async {
    final b = bs.books(ContentType.audiobook).firstWhere((b) => b.title == 'The Long Road');
    await bs.resume(b);
    expect(h.services.playback.current!.title, 'Part 1.mp3');
    await bs.setSpeed(b, 1.5);
    expect(h.engine.options['speed'], '1.50');
    expect(h.engine.options['audio-pitch-correction'], 'yes');
    await h.services.playback.next();
    h.engine.emitPosition(const Duration(minutes: 12));
    now = now.add(const Duration(seconds: 6));
    h.engine.emitPosition(const Duration(minutes: 12, seconds: 1));
    expect(bs.statusOf(b), contains('% ·'));
    // "Kill" the app: a fresh store reads what was saved.
    final again = BookStore(await SharedPreferences.getInstance(), h.services.library, h.services.playback, clock: () => now);
    final pr = again.progressOf(b.key);
    expect(pr.trackId, b.tracks[1].stableId);
    expect(pr.positionMs, closeTo(const Duration(minutes: 12, seconds: 1).inMilliseconds, 1000));
    expect(pr.speed, 1.5);
    await again.resume(b);
    expect(h.engine.openedAt, const Duration(minutes: 11, seconds: 51), reason: '10 s rewind on resume');
    // Remaining time accounts for speed.
    // Resumed at 11:51 in part 2 → 90 min − 41:51 = 48:09 left, at 1.5× = 32:06.
    expect(again.timeOf(b).remaining, const Duration(minutes: 32, seconds: 6));
    // Back to music: normal speed.
    await h.services.playback.playQueue(h.services.library.songs, 0);
    expect(h.engine.options['speed'], '1.00');
  });

  test('bookmarks: add, open, delete, survive restart', () async {
    final b = bs.books(ContentType.audiobook).firstWhere((b) => b.title == 'The Long Road');
    await bs.resume(b);
    h.engine.emitPosition(const Duration(minutes: 7));
    final bm = bs.addBookmark(b, 'Plot twist');
    final again = BookStore(await SharedPreferences.getInstance(), h.services.library, h.services.playback);
    expect(again.progressOf(b.key).bookmarks.single.name, 'Plot twist');
    await again.openBookmark(b, again.progressOf(b.key).bookmarks.single);
    expect(h.engine.openedAt, const Duration(minutes: 7));
    bs.deleteBookmark(b, bm);
    expect(bs.progressOf(b.key).bookmarks, isEmpty);
  });

  test('embedded chapters (M4B): list, jump, sleep at end of chapter', () async {
    h.engine.properties.addAll({
      'chapter-list/count': '3',
      'chapter-list/0/time': '0.0', 'chapter-list/0/title': 'Opening',
      'chapter-list/1/time': '600.5', 'chapter-list/1/title': 'Middle',
      'chapter-list/2/time': '1800.0', 'chapter-list/2/title': '',
    });
    final b = bs.books(ContentType.audiobook).firstWhere((b) => b.title == 'Single File Book');
    final props = Map.of(h.engine.properties);
    h.engine.properties.clear(); // file not loaded yet: no chapters available
    await bs.resume(b);
    expect(bs.chapters, isEmpty);
    h.engine.properties.addAll(props);
    h.engine.emitDuration(const Duration(hours: 1)); // file loaded
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(bs.chapters.map((c) => c.title), ['Opening', 'Middle', 'Chapter 3'], reason: 'read again once the file has loaded');
    await bs.goToChapter(1);
    expect(h.engine.lastSeek, const Duration(milliseconds: 600500));
    expect(bs.currentChapter(), 1);
    bs.sleepEndOfChapter();
    await h.services.playback.play();
    h.engine.emitDuration(const Duration(hours: 1));
    h.engine.emitPosition(const Duration(seconds: 1799, milliseconds: 800));
    expect(h.engine.isPlaying, isFalse, reason: 'paused at the end of the chapter');
    expect(bs.sleepAtChapterEnd, isFalse);
  });

  test('finished near the end of the last file; mark as not finished resets', () async {
    final b = bs.books(ContentType.audiobook).firstWhere((b) => b.title == 'Single File Book');
    await bs.resume(b);
    h.engine.emitDuration(const Duration(hours: 1));
    now = now.add(const Duration(seconds: 6));
    h.engine.emitPosition(const Duration(minutes: 59, seconds: 30));
    expect(bs.progressOf(b.key).finished, isTrue);
    expect(bs.statusOf(b), 'finished');
    bs.setFinished(b, false);
    expect(bs.statusOf(b), 'new');
  });

  test('books stay out of music insights and Music Presets by default', () async {
    final ins = h.services.get<InsightsService>();
    final sp = h.services.get<SoundPresets>();
    sp.select('rock');
    final b = bs.books(ContentType.audiobook).firstWhere((b) => b.title == 'The Long Road');
    await bs.resume(b);
    await Future<void>.delayed(Duration.zero);
    expect(h.engine.options['af'], isNot(contains('equalizer')), reason: 'spoken audio unprocessed');
    // A long listen to a book is not recorded.
    final before = ins.history.sessions.length;
    h.engine.emitPosition(const Duration(minutes: 10));
    await h.services.playback.next();
    await h.services.playback.stop();
    expect(ins.history.sessions.length, before);
    // Music again: presets come back.
    await h.services.playback.playQueue(h.services.library.songs, 0);
    await Future<void>.delayed(Duration.zero);
    expect(h.engine.options['af'], contains('equalizer'));
    // Opt in to processing spoken audio.
    bs.setProcessSpoken(true);
    await bs.resume(b);
    await Future<void>.delayed(Duration.zero);
    expect(h.engine.options['af'], contains('equalizer'));
  });

  testWidgets('Audiobooks screens: list, book page, speed', (tester) async {
    final app = await pumpApp(tester);
    final lib = app.services.library;
    lib.addTracks(book());
    await tester.pump();
    final root = (app.nav.top as MenuPage).entries.map((e) => e.label).toList();
    expect(root.indexOf('Audiobooks'), root.indexOf('Music') + 1);
    await go(tester, app, 'Audiobooks');
    await go(tester, app, 'The Long Road');
    expect((app.nav.top as MenuPage).entries.map((e) => e.label), containsAll(['Start', 'Chapters', 'Bookmarks', 'Speed', 'Sleep Timer', 'Mark as Finished']));
    await go(tester, app, 'Speed');
    await go(tester, app, '1.25×');
    expect(app.services.get<BookStore>().progressOf(LibraryController.albumKey(book().first)).speed, 1.25);
    await settle(tester);
  });
}
