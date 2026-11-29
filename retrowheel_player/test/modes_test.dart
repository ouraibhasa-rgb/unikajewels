import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/player/system_media.dart';
import 'package:retrowheel/ui/pages/menu_page.dart';
import 'package:retrowheel/ui/player_modes.dart';
import 'package:retrowheel/ui/widgets/click_wheel.dart';

import 'ui_music_test.dart' show pumpApp, go, settle;

void main() {
  testWidgets('Simple Mode: large simple menu, confirmed exit, persists', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Settings');
    await go(tester, h, 'Simple Mode (music device)');
    expect(h.nav.top.title, 'RetroWheel');
    final labels = (h.nav.top as MenuPage).entries.map((e) => e.label).toList();
    expect(labels, ['Songs', 'Albums', 'Audiobooks', 'Shuffle All', 'Transfer Music', 'Battery & Music Sources', 'Exit Simple Mode']);
    expect(h.services.settings.textScale, greaterThanOrEqualTo(1.3));
    expect(h.services.settings.reduceMotion, isTrue);
    expect(h.services.settings.prefs.getBool('ui.simpleMode'), isTrue);
    await go(tester, h, 'Exit Simple Mode');
    await go(tester, h, 'Stay in Simple Mode');
    expect(h.services.settings.simpleMode, isTrue, reason: 'exit needs confirmation');
    await go(tester, h, 'Exit Simple Mode');
    await go(tester, h, 'Exit to the Full Menu');
    expect(h.services.settings.simpleMode, isFalse);
    expect((h.nav.top as MenuPage).entries.map((e) => e.label), contains('Music Presets'));
    await settle(tester);
  });

  testWidgets('Dim screen and Mini Player never lose playback state', (tester) async {
    final h = await pumpApp(tester);
    final pb = h.services.playback;
    await pb.playQueue(h.services.library.songs, 2);
    final queue = List.of(pb.queue);
    h.engine.emitPosition(const Duration(seconds: 42));
    // Dim Music Screen fills the window (no device frame or wheel).
    h.nav.push(DimPlayerPage());
    await tester.pump();
    expect(find.byType(ClickWheel), findsNothing);
    expect(find.textContaining('uses more battery'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter); // center = play/pause
    await tester.pump();
    expect(pb.playing, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(pb.playing, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // MENU exits
    await tester.pump();
    expect(find.byType(ClickWheel), findsOneWidget);
    // Mini Player: touch buttons with labels.
    h.nav.push(CompactPlayerPage());
    await tester.pump();
    expect(find.byTooltip('Pause'), findsOneWidget);
    expect(find.textContaining('Plays on: This device'), findsOneWidget);
    await tester.tap(find.byTooltip('Next'));
    await tester.pump();
    expect(pb.index, 3);
    await tester.tap(find.byTooltip('Previous'));
    await tester.pump();
    h.nav.back();
    await tester.pump();
    expect(pb.queue, queue, reason: 'display modes never change the queue');
    expect(pb.playing, isTrue);
    await settle(tester);
  });

  testWidgets('privacy: hide song titles on lock screen and widget', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Settings');
    await go(tester, h, 'Display & Screen-Off');
    expect((h.nav.top as MenuPage).entries.map((e) => e.label), containsAll(['A. Background Audio', 'B. Dim Music Screen', 'C. System Always-On Display', 'Mini Player']));
    await go(tester, h, 'Hide Song Titles on Lock Screen & Widget');
    expect(SystemMedia.hideTitles, isTrue);
    expect(h.services.settings.hideTitles, isTrue);
    await go(tester, h, 'Hide Song Titles on Lock Screen & Widget');
    expect(SystemMedia.hideTitles, isFalse);
    await settle(tester);
  });

  testWidgets('Now Playing options show where it plays and from where', (tester) async {
    final h = await pumpApp(tester);
    await h.services.playback.playQueue(h.services.library.songs, 0);
    await go(tester, h, 'Now Playing');
    h.nav.centerLong();
    await tester.pump();
    final labels = (h.nav.top as MenuPage).entries.map((e) => e.label).toList();
    expect(labels.first, 'Plays on: This device');
    expect(labels, containsAll(['Mini Player', 'Dim Music Screen']));
    await settle(tester);
  });
}
