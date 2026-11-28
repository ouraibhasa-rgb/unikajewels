import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/core/settings.dart';
import 'package:retrowheel/theme/wheel_theme.dart';
import 'package:retrowheel/ui/album_accent.dart';
import 'package:retrowheel/ui/expanded_panel.dart';
import 'package:retrowheel/ui/glass.dart';
import 'package:retrowheel/ui/widgets/click_wheel.dart';

import 'support/harness.dart';
import 'ui_music_test.dart' show pumpApp, go, settle;
import 'ui_test.dart' show devices;

void main() {
  group('glass readability', () {
    test('every preset keeps screen text ≥ 4.5:1 over black, white and its backdrop', () {
      for (final t in WheelPresets.all) {
        final spec = GlassSpec.resolve(t, enabled: true, lowPower: false);
        for (final bg in [Colors.black, Colors.white, t.backdrop]) {
          final blended = Color.lerp(bg, t.screen, spec.screenAlpha)!;
          expect(contrast(t.screenText, blended), greaterThanOrEqualTo(4.5), reason: '${t.id} over $bg');
        }
      }
    });

    test('glass is disabled for reduced transparency, low power and high contrast', () async {
      final h = await pumpLess();
      final st = h;
      st.setAppearance(Appearance.glass);
      expect(st.useGlass(systemHighContrast: false, systemReduceMotion: false), isTrue);
      expect(st.useGlass(systemHighContrast: true, systemReduceMotion: false), isFalse);
      st.setReduceTransparency(true);
      expect(st.useGlass(systemHighContrast: false, systemReduceMotion: false), isFalse);
      st.setReduceTransparency(false);
      st.setLowPower(true);
      expect(st.useGlass(systemHighContrast: false, systemReduceMotion: false), isFalse);
      st.setLowPower(false);
      st.setAppearance(Appearance.system);
      expect(st.useGlass(systemHighContrast: false, systemReduceMotion: true), isFalse);
      st.setAppearance(Appearance.classic);
      expect(st.useGlass(systemHighContrast: false, systemReduceMotion: false), isFalse);
      expect(GlassSpec.resolve(WheelPresets.all.first, enabled: true, lowPower: true).blur, lessThan(10));
    });

    test('album accent stays readable with selection text', () {
      final pixels = Uint8List.fromList([for (var i = 0; i < 64; i++) ...[250, 240, 60, 255]]); // pale yellow art
      for (final t in WheelPresets.all) {
        final c = accentFromPixels(pixels, t.highlightText);
        expect(contrast(c, t.highlightText), greaterThanOrEqualTo(4.5), reason: t.id);
      }
      expect(accentFromPixels(Uint8List(0), Colors.white), isNotNull);
    });
  });

  testWidgets('glass appearance renders blur, keeps layout and does not interrupt playback', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    await go(tester, h, 'Amber');
    final opens = h.engine.calls.where((c) => c == 'open').length;
    final before = tester.getRect(find.byType(ClickWheel));
    h.services.settings.setAppearance(Appearance.glass);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsWidgets);
    expect(find.byType(GlassBackdrop), findsOneWidget);
    expect(tester.getRect(find.byType(ClickWheel)), before, reason: 'proportions unchanged');
    h.services.settings.setReduceTransparency(true);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing, reason: 'opaque fallback');
    h.services.settings.setReduceTransparency(false);
    for (final id in ['midnight', 'high_contrast', 'pearl']) {
      h.services.theme.applyById(id);
      await tester.pump();
    }
    // Wheel gestures still work under glass.
    h.nav.popToRoot();
    await tester.pump(const Duration(milliseconds: 300));
    final r = tester.getRect(find.byType(ClickWheel));
    await tester.tapAt(Offset(r.center.dx, r.bottom - 8));
    await tester.pump();
    expect(h.engine.calls.where((c) => c == 'open').length, opens, reason: 'appearance changes never reload audio');
    expect(h.engine.calls, contains('playOrPause'));
    await settle(tester);
  });

  group('expanded layout', () {
    testWidgets('desktop shows panel beside the classic device; phones keep classic only', (tester) async {
      final h = await pumpApp(tester, size: const Size(1600, 1000));
      h.services.settings.setExpandedLayout(true);
      await tester.pump();
      expect(find.byType(ExpandedPanel), findsOneWidget);
      expect(find.byType(ClickWheel), findsOneWidget);
      Finder inPanel(Finder f) => find.descendant(of: find.byType(ExpandedPanel), matching: f);
      await tester.tap(inPanel(find.text('Up Next')));
      await tester.pump();
      await tester.tap(inPanel(find.text('Library')));
      await tester.pump();
      await tester.tap(inPanel(find.text('Amber')));
      await tester.pump();
      expect(h.services.playback.current?.title, 'Amber');
      await tester.tap(inPanel(find.text('Up Next')));
      await tester.pump();
      expect(find.byTooltip('Move down'), findsWidgets);
      await tester.tap(find.byTooltip('Move down').first);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    testWidgets('narrow screens ignore the expanded setting', (tester) async {
      final h = await pumpApp(tester, size: const Size(390, 844));
      h.services.settings.setExpandedLayout(true);
      await tester.pump();
      expect(find.byType(ExpandedPanel), findsNothing);
      await settle(tester);
    });
  });

  group('glass on every device size, scrolling and resizing', () {
    for (final e in devices.entries) {
      testWidgets(e.key, (tester) async {
        final h = await pumpApp(tester, size: e.value);
        h.services.settings.setAppearance(Appearance.glass);
        h.services.settings.setExpandedLayout(true);
        await tester.pump();
        await go(tester, h, 'Music');
        await go(tester, h, 'Songs');
        h.nav.rotate(3);
        await tester.pump();
        await go(tester, h, 'Coastline');
        tester.view.physicalSize = Size(e.value.height, e.value.width); // rotate / resize
        await tester.pump();
        expect(tester.takeException(), isNull);
        await settle(tester);
      });
    }
  });
}

Future<SettingsController> pumpLess() async {
  final h = await makeHarness();
  return h.services.settings;
}
