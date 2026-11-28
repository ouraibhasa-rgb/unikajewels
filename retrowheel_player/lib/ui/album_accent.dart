import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/settings.dart';
import '../library/library_controller.dart';
import '../player/playback_controller.dart';
import '../theme/theme_controller.dart';
import 'glass.dart';

/// Average of the saturated pixels in cover art, adjusted until the theme's
/// selection text stays readable on it. Pure function for testing.
Color accentFromPixels(Uint8List rgba, Color highlightText) {
  double r = 0, g = 0, b = 0, w = 0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final c = Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]);
    final hsv = HSVColor.fromColor(c);
    final weight = 0.15 + hsv.saturation * hsv.value; // favour colourful pixels
    r += rgba[i] * weight;
    g += rgba[i + 1] * weight;
    b += rgba[i + 2] * weight;
    w += weight;
  }
  if (w == 0) return const Color(0xFF3D8FE0);
  var c = Color.fromARGB(255, (r / w).round(), (g / w).round(), (b / w).round());
  var hsv = HSVColor.fromColor(c);
  hsv = hsv.withSaturation((hsv.saturation * 1.3).clamp(0.35, 0.9));
  c = hsv.toColor();
  // Move brightness toward whichever extreme can reach 4.5:1 with the text.
  final lighten = contrast(Colors.white, highlightText) > contrast(Colors.black, highlightText);
  for (var i = 0; i < 40 && contrast(c, highlightText) < 4.5; i++) {
    hsv = HSVColor.fromColor(c);
    hsv = hsv.withValue((hsv.value + (lighten ? 0.03 : -0.03)).clamp(0.0, 1.0));
    if (lighten && hsv.value >= 1.0) hsv = hsv.withSaturation((hsv.saturation - 0.05).clamp(0.0, 1.0));
    c = hsv.toColor();
  }
  return c;
}

/// Watches the current track and sets an unsaved accent override from its
/// artwork when the user enables album-colour accents. UI only — never
/// touches playback.
class AlbumAccentController {
  AlbumAccentController({required this.playback, required this.library, required this.theme, required this.settings}) {
    playback.addListener(_update);
    settings.addListener(_update);
  }

  final PlaybackController playback;
  final LibraryController library;
  final ThemeController theme;
  final SettingsController settings;
  String? _for;
  final Map<String, Color?> _cache = {};

  Future<void> _update() async {
    if (!settings.albumAccent) {
      _for = null;
      theme.setAccentOverride(null);
      return;
    }
    final t = playback.current;
    if (t == null || t.uri == _for) return;
    _for = t.uri;
    if (_cache.containsKey(t.uri)) {
      theme.setAccentOverride(_cache[t.uri]);
      return;
    }
    Color? c;
    try {
      final bytes = await library.artworkFor(t);
      if (bytes != null) {
        final codec = await ui.instantiateImageCodec(bytes, targetWidth: 24, targetHeight: 24);
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data != null) c = accentFromPixels(data.buffer.asUint8List(), theme.baseTheme.highlightText);
      }
    } catch (_) {}
    _cache[t.uri] = c;
    if (_for == t.uri) theme.setAccentOverride(c);
  }

  void dispose() {
    playback.removeListener(_update);
    settings.removeListener(_update);
  }
}
