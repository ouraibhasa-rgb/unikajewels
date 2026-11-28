import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/app.dart';
import 'package:retrowheel/ui/music_pages.dart';
import 'package:retrowheel/ui/pages/menu_page.dart';

import 'support/harness.dart';
import 'ui_test.dart' show devices;

Future<Harness> pumpApp(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h = await tester.runAsync(() => makeHarness(tracks: sampleTracks()));
  h!.services.settings.setTextScale(textScale);
  await tester.pumpWidget(RetroWheelApp(services: h.services));
  await tester.pump();
  return h;
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> go(WidgetTester tester, Harness h, String label) async {
  final page = h.nav.top as MenuPage;
  final i = page.entries.indexWhere((e) => e.label == label);
  expect(i, isNot(-1), reason: '"$label" not in ${page.title}: ${page.entries.map((e) => e.label).toList()}');
  h.nav.rotate(i - page.selected);
  h.nav.center();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

void main() {
  testWidgets('search: typing filters, space does not toggle playback, enter plays', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Search');
    await tester.enterText(find.byType(TextField), 'coast');
    await tester.pump();
    expect(find.text('Coastline'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(h.engine.calls, isNot(contains('playOrPause')), reason: 'space typed into the field');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump(const Duration(milliseconds: 300));
    expect(h.services.playback.current?.title, 'Coastline');
    await settle(tester);
  });

  testWidgets('create a playlist with a name, add songs via picker, reorder, remove', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Playlists');
    await go(tester, h, 'Create Playlist');
    await tester.enterText(find.byType(TextField).first, 'Road Trip');
    await go(tester, h, 'Create and Add Songs…');
    expect(h.nav.top, isA<TrackPickerPage>());
    await tester.enterText(find.byType(TextField), 'nova');
    await tester.pump();
    await go(tester, h, 'Amber');
    await go(tester, h, 'Blue Hour');
    await go(tester, h, 'Add 2 Selected');
    final pl = h.services.playlists.playlists.single;
    expect(pl.name, 'Road Trip');
    expect(h.services.playlists.resolve(pl.id).playable.map((t) => t.title), ['Amber', 'Blue Hour']);
    // Reorder through accessible controls.
    final page = h.nav.top as MenuPage;
    page.selected = page.entries.indexWhere((e) => e.label == 'Blue Hour');
    h.nav.centerLong();
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, h, 'Move Up');
    expect(h.services.playlists.resolve(pl.id).playable.map((t) => t.title), ['Blue Hour', 'Amber']);
    page.selected = page.entries.indexWhere((e) => e.label == 'Amber');
    h.nav.centerLong();
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, h, 'Remove from Playlist');
    expect(h.services.playlists.resolve(pl.id).playable.map((t) => t.title), ['Blue Hour']);
    expect(h.services.library.count, 6);
    await settle(tester);
  });

  testWidgets('add current song from Now Playing; duplicate prompt', (tester) async {
    final h = await pumpApp(tester);
    final id = h.services.playlists.create('Faves', tracks: [h.services.library.songs.first]);
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    await go(tester, h, 'Amber');
    h.nav.centerLong();
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, h, 'Add to Playlist…');
    await go(tester, h, 'Faves');
    expect(h.nav.top.title, contains('already in Faves'));
    await go(tester, h, 'Skip Duplicates');
    expect(h.services.playlists.byId(id)!.trackIds.length, 1);
    await settle(tester);
  });

  testWidgets('track options: play next & up next editing', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    await go(tester, h, 'Amber');
    h.nav.popToRoot();
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    final page = h.nav.top as MenuPage;
    page.selected = page.entries.indexWhere((e) => e.label == 'Drift');
    h.nav.centerLong();
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, h, 'Play Next');
    expect(h.services.playback.queue[h.services.playback.index + 1].title, 'Drift');
    h.nav.popToRoot();
    await go(tester, h, 'Up Next');
    expect(find.text('Drift'), findsWidgets);
    await settle(tester);
  });

  testWidgets('sleep timer, audio, accessibility menus work and persist', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux; // normalization is desktop-only
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final h = await pumpApp(tester);
    await go(tester, h, 'Settings');
    await go(tester, h, 'Sleep Timer');
    await go(tester, h, '30 minutes');
    expect(h.services.playback.sleepTimer.active, isTrue);
    await go(tester, h, 'Accessibility');
    await go(tester, h, 'Text Size');
    expect(h.services.settings.textScale, 1.15);
    await go(tester, h, 'Reduce Motion');
    expect(h.services.settings.reduceMotion, isTrue);
    await go(tester, h, 'High Contrast Theme');
    expect(h.services.theme.theme.id, 'high_contrast');
    h.nav.back();
    await go(tester, h, 'Audio');
    await go(tester, h, 'Volume Normalization');
    expect(h.services.settings.audio.normalize, isTrue);
    expect(h.services.settings.prefs.getString('audio.v1'), contains('"n":true'));
    h.services.playback.setSleepTimer(null);
    await settle(tester);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('theme change keeps playback, queue and navigation position', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    await go(tester, h, 'Coastline');
    final stack = h.nav.stack.length;
    final opens = h.engine.calls.where((c) => c == 'open').length;
    for (final id in ['midnight', 'monochrome', 'classic_silver', 'high_contrast']) {
      h.services.theme.applyById(id);
      await tester.pump();
    }
    expect(h.services.playback.current?.title, 'Coastline');
    expect(h.services.playback.playing, isTrue);
    expect(h.engine.calls.where((c) => c == 'open').length, opens, reason: 'no reload of audio');
    expect(h.nav.stack.length, stack);
    await settle(tester);
  });

  group('new screens on every device size and at 200% text', () {
    for (final entry in {...devices, 'small phone 200% text': const Size(360, 640)}.entries) {
      testWidgets(entry.key, (tester) async {
        final h = await pumpApp(tester, size: entry.value, textScale: entry.key.contains('200%') ? 2.0 : 1.0);
        h.services.playlists.create('Mix', tracks: h.services.library.songs);
        await go(tester, h, 'Music');
        await go(tester, h, 'Search');
        await tester.enterText(find.byType(TextField), 'a');
        await tester.pump();
        h.nav.popToRoot();
        await go(tester, h, 'Music');
        await go(tester, h, 'Playlists');
        await go(tester, h, 'Mix');
        await go(tester, h, 'Play');
        h.nav.centerLong();
        await tester.pump(const Duration(milliseconds: 300));
        await go(tester, h, 'Lyrics');
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
        h.nav.popToRoot();
        await go(tester, h, 'Up Next');
        h.nav.popToRoot();
        await go(tester, h, 'Music');
        await go(tester, h, 'Playlists');
        await go(tester, h, 'Create Playlist');
        expect(tester.takeException(), isNull);
        await settle(tester);
      });
    }
  });
}
