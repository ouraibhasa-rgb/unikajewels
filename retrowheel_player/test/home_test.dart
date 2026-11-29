import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/core/personal_text.dart';
import 'package:retrowheel/core/settings.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/nav/nav.dart';
import 'package:retrowheel/ui/idle_return.dart';
import 'package:retrowheel/ui/menus.dart';
import 'package:retrowheel/ui/pages/menu_page.dart';
import 'package:retrowheel/ui/pages/now_playing_page.dart';
import 'package:retrowheel/ui/pages/text_page.dart';
import 'package:retrowheel/ui/personal_pages.dart';
import 'package:retrowheel/ui/playback_indicator.dart';

import 'support/harness.dart';
import 'ui_music_test.dart' show pumpApp, go, settle;

class _Exempt extends MenuPage with IdleExempt {
  _Exempt() : super('Editing', (s) => const [MenuEntry('x')]);
}

Future<void> idle(WidgetTester tester, int seconds) async {
  await tester.pump(Duration(seconds: seconds));
  await tester.pump();
}

void main() {
  group('personal text', () {
    test('plain text only: controls and bidi overrides removed, any script kept, grapheme-safe limit', () {
      expect(PersonalText.sanitize('Hi\u202Eevil\u202C\nthere\t!', 40), 'Hievil there !');
      expect(PersonalText.sanitize('  <b>Sam</b>  ', 40), '<b>Sam</b>', reason: 'shown literally, never as markup');
      expect(PersonalText.sanitize('さくらの音楽', 40), 'さくらの音楽');
      expect(PersonalText.sanitize('موسيقى سارة', 40), 'موسيقى سارة');
      final family = '👨‍👩‍👧' * 3;
      expect(PersonalText.sanitize(family, 2), '👨‍👩‍👧👨‍👩‍👧', reason: 'emoji never cut in half');
      expect(PersonalText.sanitize('é' * 30, 24).length, 24);
    });

    testWidgets('header decorates the main menu only; labels and metadata unchanged; reset', (tester) async {
      final h = await pumpApp(tester);
      final handle = tester.ensureSemantics();
      final pt = h.services.get<PersonalText>();
      pt.set(PersonalField.header, "Sam's Wheel");
      pt.set(PersonalField.signature, 'Made with love');
      h.nav.refresh();
      await tester.pump();
      expect(find.text("Sam's Wheel"), findsOneWidget);
      expect(find.bySemanticsLabel('RetroWheel'), findsWidgets, reason: 'screen reader keeps the standard title');
      await go(tester, h, 'Music');
      expect(find.text("Sam's Wheel"), findsNothing);
      expect(find.text('Music'), findsWidgets);
      await h.services.playback.playQueue(h.services.library.songs, 0);
      openNowPlaying(h.services);
      await tester.pump();
      expect(find.text(h.services.playback.current!.title), findsOneWidget, reason: 'metadata is never replaced');
      h.nav.popToRoot();
      await go(tester, h, 'Themes');
      await go(tester, h, 'Personal Text');
      await go(tester, h, 'Reset Personal Text');
      expect(h.nav.top.title, 'Reset Personal Text?');
      await go(tester, h, 'Reset');
      expect(pt.isEmpty, isTrue);
      handle.dispose();
      await settle(tester);
    });

    testWidgets('editor shows a live preview and count, then saves', (tester) async {
      final h = await pumpApp(tester);
      h.nav.push(personalTextMenu());
      await tester.pump();
      await go(tester, h, 'Nickname');
      expect(h.nav.top, isA<PersonalEditPage>());
      await tester.enterText(find.byType(TextField), 'Ana\u0007 María');
      await tester.pump();
      final page = h.nav.top as PersonalEditPage;
      expect(page.entries.map((e) => e.label), containsAll(['Preview: Ana María', '9 of 24 characters']));
      await go(tester, h, 'Save');
      expect(h.services.get<PersonalText>()[PersonalField.nickname], 'Ana María');
      expect(h.services.get<PersonalText>().welcomeLine, 'Welcome back, Ana María');
      await settle(tester);
    });
  });

  group('return to Now Playing', () {
    testWidgets('after 30 s idle while playing; MENU goes back to the same place', (tester) async {
      final h = await pumpApp(tester);
      expect(h.services.settings.idleReturnSec, 30, reason: 'default');
      await h.services.playback.playQueue(h.services.library.songs, 0);
      await go(tester, h, 'Music');
      await go(tester, h, 'Songs');
      h.nav.rotate(2);
      final songs = h.nav.top as MenuPage;
      await idle(tester, 20);
      h.nav.rotate(1); // interaction resets the timer
      await idle(tester, 20);
      expect(h.nav.top, same(songs));
      await idle(tester, 11);
      expect(h.nav.top, isA<NowPlayingPage>());
      h.nav.back();
      expect(h.nav.top, same(songs));
      expect(songs.selected, 3, reason: 'browsing position kept');
      h.services.playback.stop();
      await settle(tester);
    });

    testWidgets('never when paused, off, exempt, typing, a question, accessibility, background', (tester) async {
      final h = await pumpApp(tester);
      final ir = h.services.get<IdleReturn>();
      final pb = h.services.playback;
      await pb.playQueue(h.services.library.songs, 0);
      Future<void> check(String why, void Function() setup, {void Function()? undo}) async {
        h.nav.popToRoot();
        setup();
        await tester.pump();
        await idle(tester, 61);
        expect(h.nav.stack.whereType<NowPlayingPage>(), isEmpty, reason: why);
        undo?.call();
      }

      await check('paused', pb.pause, undo: pb.play);
      await check('off', () => h.services.settings.setIdleReturnSec(0), undo: () => h.services.settings.setIdleReturnSec(15));
      await check('exempt page', () => h.nav.push(_Exempt()));
      await check('dialog', () => h.nav.push(MenuPage('Clear Library?', (s) => const [MenuEntry('Cancel')])));
      // Search is a header page.
      h.nav.popToRoot();
      await go(tester, h, 'Music');
      await go(tester, h, 'Search');
      await idle(tester, 61);
      expect(h.nav.top.title, 'Search');
      await check('screen reader', () => ir.accessibleNavigation = true, undo: () => ir.accessibleNavigation = false);
      await check('background', () => ir.resumed = false, undo: () => ir.resumed = true);
      // And it works again once nothing blocks it (15 s now).
      h.nav.popToRoot();
      await go(tester, h, 'Settings');
      await idle(tester, 16);
      expect(h.nav.top, isA<NowPlayingPage>());
      // Playback ended: no return to an empty screen.
      h.nav.popToRoot();
      pb.stop();
      await idle(tester, 61);
      expect(h.nav.stack.length, 1);
      await settle(tester);
    });
  });

  group('playback indicator', () {
    testWidgets('compact in the status bar; tap opens Now Playing; freezes when paused, reduced motion or low power', (tester) async {
      final h = await pumpApp(tester);
      final st = h.services.settings;
      expect(find.byKey(const ValueKey('status-indicator')), findsNothing, reason: 'nothing playing: no empty indicator');
      await h.services.playback.playQueue(h.services.library.songs, 0);
      h.nav.popToRoot();
      await tester.pump();
      PlaybackIndicator ind() => tester.widget<PlaybackIndicator>(find.byType(PlaybackIndicator));
      expect(ind().animate, isTrue);
      h.services.playback.pause();
      await tester.pump();
      expect(ind().animate, isFalse);
      expect(ind().paused, isTrue);
      h.services.playback.play();
      expect(indicatorStillReason(h.services), isNull);
      st.setReduceMotion(true);
      await tester.pump();
      expect(ind().animate, isFalse);
      expect(indicatorStillReason(h.services), contains('Reduce Motion'));
      st.setReduceMotion(false);
      st.setLowPower(true);
      await tester.pump();
      expect(ind().animate, isFalse);
      expect(indicatorStillReason(h.services), contains('Low-Power'));
      st.setLowPower(false);
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      expect(ind().animate, isFalse);
      expect(indicatorStillReason(h.services), contains('Remove animations'));
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pump();
      expect(ind().animate, isTrue);
      st.setLowPower(false);
      st.setIndicatorArt(true);
      await tester.pump();
      expect(find.descendant(of: find.byKey(const ValueKey('status-indicator')), matching: find.byType(TrackArtwork)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('status-indicator')));
      await tester.pump();
      expect(h.nav.top, isA<NowPlayingPage>());
      expect(find.byKey(const ValueKey('status-indicator')), findsNothing, reason: 'not repeated on Now Playing');
      expect(find.byType(PlaybackIndicator), findsNothing, reason: 'compact: no large view');
      st.setIndicator(IndicatorStyle.full);
      await tester.pump();
      expect(find.byType(PlaybackIndicator), findsOneWidget);
      st.setIndicator(IndicatorStyle.off);
      h.nav.popToRoot();
      await tester.pump();
      expect(find.byType(PlaybackIndicator), findsNothing);
      h.services.playback.stop();
      await settle(tester);
    });

    test('frozen bars do not move', () {
      final a = PlaybackIndicatorHeights.at(1.0, moving: false);
      final b = PlaybackIndicatorHeights.at(7.3, moving: false);
      expect(a, b);
      expect(PlaybackIndicatorHeights.at(1.0, moving: true), isNot(PlaybackIndicatorHeights.at(1.4, moving: true)));
    });
  });

  group('Now Playing', () {
    testWidgets('clear wheel mode, destination, book line; long titles in several scripts fit', (tester) async {
      final h = await pumpApp(tester, size: const Size(320, 568));
      final long = [
        Track(uri: '/m/a.mp3', title: 'An Extremely Long Song Title That Goes On And On Past The Edge Of Any Small Screen', artist: 'Someone With A Long Name', album: 'Album', kind: MediaKind.audio),
        Track(uri: '/m/b.mp3', title: '非常に長い日本語の曲名がここに入ります、画面の端を越えるほど長い', artist: '歌手', album: 'アルバム', kind: MediaKind.audio),
        Track(uri: '/m/c.mp3', title: 'عنوان أغنية طويل جداً باللغة العربية يتجاوز حافة الشاشة', artist: 'فنان', album: 'ألبوم', kind: MediaKind.audio),
      ];
      h.services.settings.setIndicator(IndicatorStyle.full);
      for (var i = 0; i < long.length; i++) {
        await h.services.playback.playQueue(long, i);
        openNowPlaying(h.services);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      // The bar grows from the centre out to both ends.
      final track = tester.getRect(find.byKey(const ValueKey('progress-track')));
      final row = tester.getRect(find.ancestor(of: find.byKey(const ValueKey('progress-track')), matching: find.byType(Expanded)).first);
      expect((track.center.dx - row.center.dx).abs(), lessThan(1.5));
      expect(find.textContaining('Wheel: Volume'), findsOneWidget);
      expect(find.textContaining('Plays on This device'), findsOneWidget);
      h.nav.center();
      await tester.pump();
      expect(find.textContaining('Wheel: Seek'), findsOneWidget);
      h.nav.back();
      await tester.pump();
      expect(find.textContaining('Wheel: Volume'), findsOneWidget, reason: 'MENU leaves seek first');
      expect(h.nav.top, isA<NowPlayingPage>());
      h.services.playback.stop();
      await settle(tester);
    });

    test('open Now Playing is remembered for the next launch', () async {
      final h = await makeHarness(tracks: sampleTracks());
      await h.services.playback.playQueue(h.services.library.songs, 0);
      openNowPlaying(h.services);
      expect(h.services.settings.prefs.getBool('ui.npOpen'), isTrue);
      h.nav.back();
      expect(h.services.settings.prefs.getBool('ui.npOpen'), isFalse);
    });
  });


  testWidgets('explanatory rows wrap; Controls help reachable from Settings', (tester) async {
    expect(const MenuEntry('Just text').isInfo, isTrue);
    expect(MenuEntry('Pick', onSelect: () {}).isInfo, isFalse);
    expect(const MenuEntry('Value', detail: 'On').isInfo, isFalse);
    final h = await pumpApp(tester);
    await go(tester, h, 'Settings');
    await go(tester, h, 'Controls');
    expect(h.nav.top.title, 'Controls');
    expect((h.nav.top as TextPage).lines, contains('Lists never change the volume or position.'));
    await settle(tester);
  });
}
