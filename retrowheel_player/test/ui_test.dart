import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/app.dart';
import 'package:retrowheel/theme/wheel_theme.dart';
import 'package:retrowheel/ui/pages/color_edit_page.dart';
import 'package:retrowheel/ui/pages/menu_page.dart';
import 'package:retrowheel/ui/pages/now_playing_page.dart';
import 'package:retrowheel/ui/widgets/click_wheel.dart';

import 'support/harness.dart';

/// Screen sizes covering small/large phones, foldables, tablets, desktop, TV.
const devices = <String, Size>{
  'small phone 320x568': Size(320, 568),
  'fold cover 280x653': Size(280, 653),
  'phone 390x844': Size(390, 844),
  'large phone 430x932': Size(430, 932),
  'phone landscape 844x390': Size(844, 390),
  'tablet 768x1024': Size(768, 1024),
  'tablet landscape 1366x1024': Size(1366, 1024),
  'desktop 1920x1080': Size(1920, 1080),
  'tv 960x540': Size(960, 540),
};

Future<Harness> pumpApp(WidgetTester tester, {Size size = const Size(390, 844), bool withMedia = true, double textScale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final h = await tester.runAsync(() => makeHarness(tracks: withMedia ? sampleTracks() : const []));
  await tester.pumpWidget(RetroWheelApp(services: h!.services));
  await tester.pump();
  return h;
}

/// Lets toasts / overlays expire so no timers are left pending.
Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> go(WidgetTester tester, Harness h, String label) async {
  final page = h.nav.top as MenuPage;
  final i = page.entries.indexWhere((e) => e.label == label);
  expect(i, isNot(-1), reason: '"$label" not in ${page.title}');
  h.nav.rotate(i - page.selected);
  h.nav.center();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

void main() {
  testWidgets('root menu renders and navigates with the wheel', (tester) async {
    final h = await pumpApp(tester);
    expect(find.text('RetroWheel'), findsOneWidget);
    for (final l in ['Music', 'Videos', 'Shuffle Songs']) {
      expect(find.text(l), findsOneWidget);
    }
    // The list scrolls on small screens; every entry is in the menu.
    expect((h.nav.top as MenuPage).entries.map((e) => e.label),
        containsAllInOrder(['Music', 'Videos', 'Shuffle Songs', 'Transfer Music', 'Music Presets', 'Music Brain', 'Themes', 'Settings']));
    expect(find.text('Now Playing'), findsNothing);
    await go(tester, h, 'Music');
    expect(h.nav.top.title, 'Music');
    h.nav.back();
    await tester.pump(const Duration(milliseconds: 250));
    expect(h.nav.top.title, 'RetroWheel');
    h.nav.back(); // root: no-op
    expect(h.nav.stack.length, 1);
    await settle(tester);
  });

  testWidgets('empty library offers ways to add media', (tester) async {
    final h = await pumpApp(tester, withMedia: false);
    await go(tester, h, 'Music');
    expect(find.text('Scan Device'), findsOneWidget);
    expect(find.text('Add Files'), findsOneWidget);
    h.nav.popToRoot();
    await go(tester, h, 'Shuffle Songs');
    expect(find.textContaining('No songs yet'), findsOneWidget);
    await settle(tester);
  });

  testWidgets('play a song, control it, return via Now Playing', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    expect(find.text('Amber'), findsOneWidget);
    await go(tester, h, 'Coastline');
    expect(h.nav.top, isA<NowPlayingPage>());
    expect(h.engine.calls, contains('open'));
    expect(find.text('Coastline'), findsOneWidget);
    expect(find.text('Kite'), findsOneWidget);
    expect(find.text('3 of 4'), findsOneWidget);

    // Wheel = volume.
    h.nav.rotate(-4);
    await tester.pump();
    expect(h.services.playback.volume, 90);

    // Center → scrub mode; MENU leaves scrub mode first.
    h.nav.center();
    final np = h.nav.top as NowPlayingPage;
    expect(np.mode, WheelMode.scrub);
    h.nav.back();
    expect(np.mode, WheelMode.volume);
    expect(h.nav.top, same(np));

    // Long-press center → Now Playing options → Add to Favorites.
    h.nav.centerLong();
    await tester.pump(const Duration(milliseconds: 300));
    expect(h.nav.top.title, 'Now Playing');
    await go(tester, h, 'Add to Favorites');
    expect(h.services.library.favorites.single.title, 'Coastline');
    expect(h.nav.top, isA<NowPlayingPage>(), reason: 'returns to Now Playing');

    // Touch controls on screen.
    await tester.tap(find.bySemanticsLabel('Repeat'));
    await tester.pump();
    expect(h.services.playback.repeat.name, 'all');

    h.nav.popToRoot();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Now Playing'), findsOneWidget);
    await go(tester, h, 'Now Playing');
    expect(h.nav.top, isA<NowPlayingPage>());
    await settle(tester);
  });

  testWidgets('wheel buttons drive playback', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Shuffle Songs');
    final wheel = find.byType(ClickWheel);
    final box = tester.getRect(wheel);
    final start = h.services.playback.index;
    await tester.tapAt(Offset(box.right - 8, box.center.dy)); // ⏭
    await tester.pump();
    expect(h.services.playback.index, start + 1);
    final playing = h.services.playback.playing;
    await tester.tapAt(Offset(box.center.dx, box.bottom - 8)); // ⏯
    await tester.pump();
    expect(h.services.playback.playing, !playing);
    await tester.tapAt(Offset(box.center.dx, box.top + 8)); // MENU
    await tester.pump(const Duration(milliseconds: 250));
    expect(h.nav.top.title, 'RetroWheel');
    await settle(tester);
  });

  testWidgets('circular drag on the wheel scrolls the menu', (tester) async {
    final h = await pumpApp(tester);
    final page = h.nav.top as MenuPage;
    final r = tester.getRect(find.byType(ClickWheel));
    final c = r.center;
    final rad = r.width * 0.38;
    // Clockwise quarter turn starting at 12 o'clock.
    final g = await tester.startGesture(c + Offset(0, -rad));
    for (var deg = 6; deg <= 90; deg += 6) {
      final a = (deg - 90) * 3.14159265 / 180;
      await g.moveTo(c + Offset(rad * _cos(a), rad * _sin(a)));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await g.up();
    await tester.pump();
    expect(page.selected, greaterThan(0));
    expect(page.selected, lessThan(page.entries.length));
    await settle(tester);
  });

  testWidgets('tapping list rows selects them (touch-first users)', (tester) async {
    final h = await pumpApp(tester);
    await tester.tap(find.text('Videos'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(h.nav.top.title, 'Videos');
    await tester.tap(find.text('Road Trip'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(h.services.playback.current!.title, 'Road Trip');
    expect(h.nav.top, isA<NowPlayingPage>());
    h.nav.center(); // video: center → fullscreen request
    expect(h.nav.fullscreen, isTrue);
    h.nav.back();
    expect(h.nav.fullscreen, isFalse);
    await settle(tester);
  });

  testWidgets('keyboard / remote navigation', (tester) async {
    final h = await pumpApp(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 250));
    expect(h.nav.top.title, 'Audiobooks', reason: 'second main-menu entry');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 250));
    expect(h.nav.top.title, 'RetroWheel');
    await settle(tester);
  });

  testWidgets('themes apply instantly and custom colours are editable', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Themes');
    await go(tester, h, 'Neon Night');
    expect(h.services.theme.theme.id, 'neon');
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, WheelPresets.byId('neon').backdrop);

    await go(tester, h, 'Customize Colors');
    await go(tester, h, 'Wheel');
    expect(h.nav.top, isA<ColorEditPage>());
    final before = h.services.theme.theme.wheel;
    h.nav.center(); // → saturation
    h.nav.center(); // → brightness
    h.nav.rotate(10);
    await tester.pump();
    expect(h.services.theme.theme.wheel, isNot(before));
    expect(h.services.theme.theme.id, 'custom');
    await settle(tester);
  });

  testWidgets('settings toggles and clear library', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Settings');
    await go(tester, h, 'Clicker');
    expect(h.services.theme.clicker, isFalse);
    await go(tester, h, 'Clear Library');
    await go(tester, h, 'Clear');
    expect(h.services.library.count, 0);
    expect(h.nav.stack.length, 1);
    await settle(tester);
  });

  testWidgets('long lists window correctly while scrolling', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    final page = h.nav.top as MenuPage;
    h.nav.rotate(100); // clamps at end
    await tester.pump();
    expect(page.selected, page.entries.length - 1);
    expect(find.text('Drift'), findsOneWidget);
    h.nav.rotate(-100);
    await tester.pump();
    expect(page.selected, 0);
    await settle(tester);
  });

  group('responsive layout (no overflow on any device)', () {
    for (final entry in devices.entries) {
      testWidgets(entry.key, (tester) async {
        final h = await pumpApp(tester, size: entry.value);
        final wheel = tester.getRect(find.byType(ClickWheel));
        expect(wheel.width, greaterThan(90), reason: 'wheel must stay usable');
        expect((wheel.width - wheel.height).abs(), lessThan(1), reason: 'wheel stays circular');
        expect(wheel.left >= 0 && wheel.right <= entry.value.width + 0.5, isTrue);
        expect(wheel.bottom <= entry.value.height + 0.5, isTrue);
        await go(tester, h, 'Music');
        await go(tester, h, 'Songs');
        await go(tester, h, 'Blue Hour');
        await tester.pump(const Duration(milliseconds: 250));
        h.nav.popToRoot();
        await go(tester, h, 'Themes');
        await go(tester, h, 'Customize Colors');
        await go(tester, h, 'Accent');
        await tester.pump(const Duration(milliseconds: 250));
        h.nav.popToRoot();
        await go(tester, h, 'Settings');
        await go(tester, h, 'About');
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
        await settle(tester);
      });
    }
  });

  testWidgets('large accessibility text does not break layout', (tester) async {
    final h = await pumpApp(tester, size: const Size(360, 640), textScale: 2.0);
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    await go(tester, h, 'Amber');
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    await settle(tester);
  });

  testWidgets('every preset renders', (tester) async {
    final h = await pumpApp(tester);
    for (final p in WheelPresets.all) {
      h.services.theme.apply(p);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: p.id);
    }
    await settle(tester);
  });
}

double _cos(double a) => _series(a, true);
double _sin(double a) => _series(a, false);
double _series(double a, bool cos) {
  // Small helper to avoid importing dart:math alongside material_ui's names.
  var term = cos ? 1.0 : a, sum = term;
  for (var n = 1; n < 12; n++) {
    term *= -a * a / ((2 * n - (cos ? 1 : 0)) * (2 * n + (cos ? 0 : 1)));
    sum += term;
  }
  return sum;
}
