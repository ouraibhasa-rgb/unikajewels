import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/theme/skin_import.dart';
import 'package:retrowheel/theme/skin_store.dart';
import 'package:retrowheel/ui/backgrounds.dart';
import 'package:retrowheel/ui/glass.dart' show contrast;
import 'package:shared_preferences/shared_preferences.dart';

import 'ui_music_test.dart' show pumpApp, go, settle;

Uint8List zip(Map<String, List<int>> files) {
  final a = Archive();
  for (final e in files.entries) {
    a.addFile(ArchiveFile.bytes(e.key, e.value));
  }
  return ZipEncoder().encodeBytes(a);
}

/// 24-bit uncompressed BMP filled with one colour.
List<int> bmp(int w, int h, int r, int g, int b) {
  final stride = ((w * 24 + 31) ~/ 32) * 4;
  final data = Uint8List(stride * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      data[y * stride + x * 3] = b;
      data[y * stride + x * 3 + 1] = g;
      data[y * stride + x * 3 + 2] = r;
    }
  }
  final bd = ByteData(54)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, 54 + data.length, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, w, Endian.little)
    ..setInt32(22, h, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  return [...bd.buffer.asUint8List(), ...data];
}

const pledit = '[Text]\r\nNormal=#00FF00\r\nCurrent=#FFFFFF\r\nNormalBG=#000000\r\nSelectedBG=#0000C6\r\nFont=Arial\r\n';

Uint8List goodSkin() => zip({
      'main.bmp': bmp(275, 116, 40, 60, 90),
      'pledit.txt': ascii.encode(pledit),
      'viscolor.txt': ascii.encode('0,0,0,\n24,33,41,\n239,49,16,\n206,41,16, // top\n'),
      'cbuttons.bmp': bmp(136, 36, 10, 10, 10),
    });

void main() {
  group('classic skin import', () {
    test('colours come from pledit, main.bmp and viscolor; report is honest', () {
      final s = importWsz(goodSkin(), 'Cool_Blue.wsz');
      expect(s.name, 'Cool Blue');
      expect(s.theme.screen, const Color(0xFF000000));
      expect(s.theme.screenText, const Color(0xFF00FF00));
      expect(s.theme.highlight, const Color(0xFF0000C6));
      expect(s.theme.body, const Color.fromARGB(255, 40, 60, 90));
      expect(s.theme.accent, const Color.fromARGB(255, 206, 41, 16));
      final byName = {for (final (w, sup, _) in s.report.items) w: sup};
      expect(byName['Playlist colours (pledit.txt)'], Support.supported);
      expect(byName['Buttons, sliders and window shapes'], Support.unsupported);
    });

    test('unreadable colours are fixed for contrast and reported', () {
      final s = importWsz(zip({'pledit.txt': ascii.encode('Normal=#101010\nNormalBG=#000000\nCurrent=#0000C0\nSelectedBG=#0000C6\n')}), 'dark.wsz');
      expect(contrast(s.theme.screenText, s.theme.screen), greaterThanOrEqualTo(4.5));
      expect(contrast(s.theme.highlightText, s.theme.highlight), greaterThanOrEqualTo(4.5));
      expect(s.report.warnings, isNotEmpty);
    });

    void refuses(Uint8List bytes, String name, Matcher msg) => expect(() => importWsz(bytes, name), throwsA(isA<SkinError>().having((e) => e.message, 'message', msg)));

    test('refuses unsafe or malformed archives', () {
      refuses(Uint8List.fromList(List.filled(100, 7)), 'x.wsz', contains('Not a valid'));
      refuses(zip({'../evil.txt': [1], 'pledit.txt': ascii.encode(pledit)}), 'x.wsz', contains('Unsafe file path'));
      refuses(zip({'C:/evil.txt': [1]}), 'x.wsz', contains('Unsafe file path'));
      refuses(zip({'pledit.txt': ascii.encode(pledit), 'gen.dll': [1, 2, 3]}), 'x.wsz', contains('never runs code'));
      refuses(zip({'pledit.txt': ascii.encode(pledit), 'x.maki': [1]}), 'x.wsz', contains('never runs code'));
      refuses(zip({for (var i = 0; i < 201; i++) 'f$i.txt': [i & 255]}), 'x.wsz', contains('Too many files'));
      refuses(zip({'readme.txt': ascii.encode('hi')}), 'x.wsz', contains('No classic skin files'));
      refuses(zip({'skin.xml': ascii.encode('<x/>'), 'pledit.txt': ascii.encode(pledit)}), 'x.wsz', contains('modern'));
      refuses(Uint8List(10), 'Modern.wal', contains('not supported'));
      refuses(zip({'main.bmp': bmp(4096, 2, 1, 1, 1)}), 'x.wsz', contains('dimensions'));
      refuses(zip({'main.bmp': [0x42, 0x4D, 1, 2]}), 'x.wsz', contains('not a valid bitmap'));
    });

    test('zip bombs: suspicious ratios and lying size headers are stopped', () {
      refuses(zip({'pledit.txt': List.filled(5 * 1024 * 1024, 0x41)}), 'bomb.wsz', anyOf(contains('zip bomb'), contains('too large')));
      // Lie: claim the file is tiny in both headers, keep the real data.
      final b = zip({'pledit.txt': ascii.encode(pledit * 50)});
      final bd = ByteData.sublistView(b);
      for (var i = 0; i < b.length - 4; i++) {
        final sig = bd.getUint32(i, Endian.little);
        if (sig == 0x02014b50) bd.setUint32(i + 24, 10, Endian.little); // central dir: uncompressed size
        if (sig == 0x04034b50) bd.setUint32(i + 22, 10, Endian.little); // local header
      }
      refuses(b, 'liar.wsz', anyOf(contains('larger than it claims'), contains('Damaged')));
    });

    test('store: duplicate names, delete, limit', () async {
      SharedPreferences.setMockInitialValues({});
      final st = SkinStore(await SharedPreferences.getInstance());
      final skin = importWsz(goodSkin(), 'Blue.wsz');
      expect(st.save(skin), 'Saved "Blue"');
      expect(st.save(skin), 'Saved "Blue (2)"');
      st.delete('Blue');
      expect(st.skins.single.theme.name, 'Blue (2)');
      final again = SkinStore(await SharedPreferences.getInstance());
      expect(again.skins.single.notes, isNotEmpty);
    });
  });

  group('backgrounds', () {
    test('only real images within limits are accepted', () async {
      await expectLater(validateBackgroundImage(Uint8List.fromList(utf8.encode('not an image at all'))), throwsA(isA<BgError>()));
      await expectLater(validateBackgroundImage(Uint8List(16 * 1024 * 1024)), throwsA(isA<BgError>()));
      final ok = Uint8List.fromList(bmp(8, 8, 200, 10, 10));
      expect(await validateBackgroundImage(ok), ok);
    });

    test('specs persist per zone and reset independently', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final st = BackgroundStore(prefs);
      final img = Uint8List.fromList(bmp(8, 8, 1, 2, 3));
      st.set(BgZone.display, const BgSpec(kind: BgKind.image).copyWith(image: img, brightness: -0.4, opacity: 0.6, protection: 0.5, fit: BoxFit.contain, align: Alignment.topCenter));
      st.set(BgZone.app, const BgSpec(kind: BgKind.gradient));
      final again = BackgroundStore(prefs);
      final d = again[BgZone.display];
      expect(d.kind, BgKind.image);
      expect(d.image, img);
      expect([d.brightness, d.opacity, d.protection, d.fit, d.align], [-0.4, 0.6, 0.5, BoxFit.contain, Alignment.topCenter]);
      expect(again[BgZone.app].kind, BgKind.gradient);
      again.reset(BgZone.display);
      expect(again[BgZone.display].kind, BgKind.none);
      expect(again[BgZone.app].kind, BgKind.gradient, reason: 'zones are independent');
      expect(prefs.getString('bg.display.img'), isNull);
    });

    testWidgets('background never touches playback; theme and queue survive look changes', (tester) async {
      final h = await pumpApp(tester);
      await h.services.playback.playQueue(h.services.library.songs, 1);
      final queue = List.of(h.services.playback.queue);
      await go(tester, h, 'Themes');
      await go(tester, h, 'Backgrounds');
      await go(tester, h, 'Player Display');
      await go(tester, h, 'Type'); // colour
      await go(tester, h, 'Type'); // gradient
      expect(h.services.get<BackgroundStore>()[BgZone.display].kind, BgKind.gradient);
      expect(find.text('Second Colour'), findsOneWidget);
      h.nav.back();
      h.nav.back();
      await tester.pump();
      await go(tester, h, 'Midnight');
      await go(tester, h, 'Undo Last Theme Change');
      expect(h.services.playback.queue, queue);
      expect(h.services.playback.index, 1);
      expect(h.nav.top.title, 'Themes', reason: 'navigation preserved');
      await settle(tester);
    });
  });
}
