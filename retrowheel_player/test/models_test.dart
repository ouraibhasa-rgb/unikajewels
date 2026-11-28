import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/theme/wheel_theme.dart';
import 'package:retrowheel/ui/widgets/click_wheel.dart';
import 'package:retrowheel/ui/widgets/format.dart';

void main() {
  group('MediaFormats', () {
    test('recognises common and exotic audio', () {
      for (final f in ['a.mp3', 'B.FLAC', 'c.m4a', 'd.opus', 'e.wma', 'f.ape', 'g.dsf', 'h.aiff', 'i.wv', 'j.alac', 'k.ogg', 'l.wav']) {
        expect(MediaFormats.kindOf(f), MediaKind.audio, reason: f);
      }
    });
    test('recognises common and exotic video', () {
      for (final f in ['a.mp4', 'b.MKV', 'c.webm', 'd.avi', 'e.mov', 'f.wmv', 'g.flv', 'h.ts', 'i.m2ts', 'j.3gp', 'k.vob', 'l.rmvb', 'm.mpeg']) {
        expect(MediaFormats.kindOf(f), MediaKind.video, reason: f);
      }
    });
    test('rejects non-media and handles odd paths', () {
      expect(MediaFormats.kindOf('notes.txt'), isNull);
      expect(MediaFormats.kindOf('cover.jpg'), isNull);
      expect(MediaFormats.kindOf('noext'), isNull);
      expect(MediaFormats.kindOf('/dir.mp3/file'), isNull);
      expect(MediaFormats.kindOf('https://x.y/song.mp3?sig=1'), MediaKind.audio);
    });
    test('audio and video sets do not overlap', () {
      expect(MediaFormats.audio.intersection(MediaFormats.video), isEmpty);
    });
  });

  group('Track', () {
    test('parses "Artist - Title" and track numbers from names', () {
      final t = Track.fromName('/x/03. Nova - Blue Hour.mp3', MediaKind.audio);
      expect(t.artist, 'Nova');
      expect(t.title, 'Blue Hour');
      expect(t.trackNo, 3);
      final u = Track.fromName('/x/07 - Song_Name.flac', MediaKind.audio);
      expect(u.title, 'Song Name');
      expect(u.trackNo, 7);
    });
    test('videos keep full name as title', () {
      final t = Track.fromName('/v/Band - Live 2020.mkv', MediaKind.video);
      expect(Track.fromName('/x/1999.mp3', MediaKind.audio).title, '1999', reason: 'bare number stays the title');
      expect(t.title, 'Band - Live 2020');
      expect(t.artist, '');
    });
    test('decodes content-uri names', () {
      final t = Track.fromName('content://media/123', MediaKind.audio, name: 'My%20Song.mp3');
      expect(t.title, 'My Song');
    });
    test('json round trip', () {
      final t = Track(uri: '/a.mp3', title: 'A', artist: 'B', album: 'C', kind: MediaKind.audio, durationMs: 1000, trackNo: 4, addedAt: 42);
      final r = Track.tryFromJson(t.toJson())!;
      expect([r.uri, r.title, r.artist, r.album, r.kind, r.durationMs, r.trackNo, r.addedAt],
          [t.uri, t.title, t.artist, t.album, t.kind, t.durationMs, t.trackNo, t.addedAt]);
    });
    test('rejects malformed json safely', () {
      expect(Track.tryFromJson(null), isNull);
      expect(Track.tryFromJson({'u': 1}), isNull);
      expect(Track.tryFromJson({'u': '/a', 't': 'x', 'k': 99}), isNull);
    });
    test('blob tracks are not persisted', () {
      expect(Track(uri: 'blob:abc', title: 'x', kind: MediaKind.audio).isPersistable, isFalse);
      expect(Track(uri: '/a.mp3', title: 'x', kind: MediaKind.audio).isPersistable, isTrue);
    });
  });

  group('WheelTheme', () {
    test('every preset defines every slot and has a unique id', () {
      final ids = <String>{};
      for (final p in WheelPresets.all) {
        expect(ids.add(p.id), isTrue, reason: 'duplicate ${p.id}');
        for (final s in ThemeSlot.values) {
          expect(p.colors.containsKey(s), isTrue, reason: '${p.id} missing ${s.name}');
        }
      }
    });
    test('selection text is readable on every preset', () {
      for (final p in WheelPresets.all) {
        final a = p.highlight.computeLuminance(), b = p.highlightText.computeLuminance();
        final ratio = (a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05));
        expect(ratio, greaterThan(3.0), reason: p.id);
        final c = p.screen.computeLuminance(), d = p.screenText.computeLuminance();
        final r2 = (c > d ? (c + .05) / (d + .05) : (d + .05) / (c + .05));
        expect(r2, greaterThan(4.5), reason: '${p.id} screen text');
      }
    });
    test('json round trip and custom edits', () {
      final t = WheelPresets.byId('ocean').withColor(ThemeSlot.accent, const Color(0xFF123456));
      final r = WheelTheme.tryFromJson(t.toJson())!;
      expect(r.id, 'custom');
      expect(r.accent, const Color(0xFF123456));
      expect(r.body, WheelPresets.byId('ocean').body);
    });
    test('unknown preset id falls back', () {
      expect(WheelPresets.byId('nope').id, WheelPresets.all.first.id);
    });
  });

  group('WheelMath', () {
    const size = 200.0;
    test('zones', () {
      expect(WheelMath.zoneFor(const Offset(100, 100), size), WheelZone.center);
      expect(WheelMath.zoneFor(const Offset(100, 10), size), WheelZone.menu);
      expect(WheelMath.zoneFor(const Offset(190, 100), size), WheelZone.next);
      expect(WheelMath.zoneFor(const Offset(100, 190), size), WheelZone.playPause);
      expect(WheelMath.zoneFor(const Offset(10, 100), size), WheelZone.previous);
    });
    test('angle delta wraps across ±pi', () {
      expect(WheelMath.delta(3.1, -3.1), closeTo(0.0832, 0.001));
      expect(WheelMath.delta(-3.1, 3.1), closeTo(-0.0832, 0.001));
      expect(WheelMath.delta(0, 1), 1);
    });
  });

  test('formatDuration', () {
    expect(formatDuration(const Duration(seconds: 5)), '0:05');
    expect(formatDuration(const Duration(minutes: 3, seconds: 7)), '3:07');
    expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    expect(formatDuration(const Duration(seconds: -4)), '0:00');
  });
}
