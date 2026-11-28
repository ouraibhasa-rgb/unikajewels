import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/core/settings.dart';
import 'package:retrowheel/ui/widgets/click_wheel.dart';

import 'ui_music_test.dart' show pumpApp, go, settle;

void main() {
  testWidgets('TV layout: full-screen list, remote hints, no wheel; auto follows the platform', (tester) async {
    final h = await pumpApp(tester, size: const Size(1920, 1080));
    expect(h.services.settings.tvLayout, isFalse, reason: 'auto, not a TV');
    h.services.settings.platformIsTv = true;
    h.services.settings.setTvMode(TvMode.auto);
    await tester.pump();
    expect(find.byType(ClickWheel), findsNothing);
    expect(find.text('Hold OK Options'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Remote: up and down move')), findsOneWidget);
    h.services.settings.setTvMode(TvMode.off);
    await tester.pump();
    expect(find.byType(ClickWheel), findsOneWidget);
    await settle(tester);
  });

  testWidgets('D-pad: arrows move, OK selects on release, holding OK opens options, Back goes back', (tester) async {
    final h = await pumpApp(tester, size: const Size(1920, 1080));
    h.services.settings.setTvMode(TvMode.on);
    await tester.pump();
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    expect(h.nav.top.title, 'Songs');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.select);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.select);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(h.nav.top.title, isNot('Songs'), reason: 'hold OK = options (opened once)');
    final optionsTitle = h.nav.top.title;
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // same branch as the remote's Back (goBack)
    await tester.pump();
    expect(h.nav.top.title, 'Songs');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(h.services.playback.hasMedia, isTrue, reason: 'short OK selects');
    expect(optionsTitle, isNotEmpty);
    await settle(tester);
  });

  testWidgets('burn-in protection: dims after inactivity, any key wakes it', (tester) async {
    final h = await pumpApp(tester, size: const Size(1920, 1080));
    h.services.settings.setTvMode(TvMode.on);
    await tester.pump();
    double opacity() => tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first).opacity;
    expect(opacity(), 1);
    await tester.pump(const Duration(minutes: 6));
    expect(opacity(), lessThan(1));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(opacity(), 1);
    await settle(tester);
  });
}
