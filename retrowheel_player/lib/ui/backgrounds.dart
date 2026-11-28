import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../nav/nav.dart';

/// Where a background is shown. Each zone is independent.
enum BgZone {
  display('Player Display'),
  app('App Background'),
  panel('Side Panel (iPad & desktop)');

  const BgZone(this.label);
  final String label;
}

enum BgKind { none, color, gradient, image, artwork }

/// A visual background. Never affects audio; images are validated on
/// import and stored on this device only.
@immutable
class BgSpec {
  const BgSpec({
    this.kind = BgKind.none,
    this.color = const Color(0xFF223344),
    this.color2 = const Color(0xFF6A3D7A),
    this.image,
    this.fit = BoxFit.cover,
    this.align = Alignment.center,
    this.brightness = 0,
    this.opacity = 1,
    this.protection = 0.35,
  });

  final BgKind kind;
  final Color color, color2;
  final Uint8List? image; // validated bytes (png/jpeg/gif/webp/bmp)
  final BoxFit fit;
  final Alignment align;

  /// -0.6 (darker) … +0.6 (lighter).
  final double brightness;
  final double opacity;

  /// Scrim behind text so lists stay readable (0 … 0.7).
  final double protection;

  BgSpec copyWith({BgKind? kind, Color? color, Color? color2, Uint8List? image, BoxFit? fit, Alignment? align, double? brightness, double? opacity, double? protection}) => BgSpec(
        kind: kind ?? this.kind,
        color: color ?? this.color,
        color2: color2 ?? this.color2,
        image: image ?? this.image,
        fit: fit ?? this.fit,
        align: align ?? this.align,
        brightness: (brightness ?? this.brightness).clamp(-0.6, 0.6),
        opacity: (opacity ?? this.opacity).clamp(0.1, 1),
        protection: (protection ?? this.protection).clamp(0, 0.7),
      );

  static const aligns = {
    'center': Alignment.center, 'top': Alignment.topCenter, 'bottom': Alignment.bottomCenter,
    'left': Alignment.centerLeft, 'right': Alignment.centerRight,
  };
  static const fits = {'cover': BoxFit.cover, 'contain': BoxFit.contain, 'fill': BoxFit.fill};

  Map<String, Object?> toJson() => {
        'k': kind.name, 'c': color.toARGB32(), 'c2': color2.toARGB32(),
        'f': fits.entries.firstWhere((e) => e.value == fit).key,
        'a': aligns.entries.firstWhere((e) => e.value == align, orElse: () => aligns.entries.first).key,
        'b': brightness, 'o': opacity, 'p': protection,
      };

  static BgSpec fromJson(Object? j, Uint8List? image) {
    if (j is! Map) return const BgSpec();
    double d(String k, double def) => j[k] is num ? (j[k] as num).toDouble() : def;
    final kind = BgKind.values.where((k) => k.name == j['k']).firstOrNull ?? BgKind.none;
    return BgSpec(
      kind: kind == BgKind.image && image == null ? BgKind.none : kind,
      color: j['c'] is int ? Color(j['c'] as int) : const Color(0xFF223344),
      color2: j['c2'] is int ? Color(j['c2'] as int) : const Color(0xFF6A3D7A),
      image: image,
      fit: fits[j['f']] ?? BoxFit.cover,
      align: aligns[j['a']] ?? Alignment.center,
    ).copyWith(brightness: d('b', 0), opacity: d('o', 1), protection: d('p', 0.35));
  }
}

class BgError implements Exception {
  BgError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Validates an image without fully decoding it: type by magic bytes,
/// size and pixel dimensions.
Future<Uint8List> validateBackgroundImage(Uint8List b) async {
  const maxBytes = 15 * 1024 * 1024;
  const maxSide = 8192;
  if (b.length > maxBytes) throw BgError('Image is larger than 15 MB');
  bool starts(List<int> sig, [int at = 0]) => b.length > at + sig.length && List.generate(sig.length, (i) => b[at + i]).join(',') == sig.join(',');
  final ok = starts([0x89, 0x50, 0x4E, 0x47]) || starts([0xFF, 0xD8, 0xFF]) || starts([0x47, 0x49, 0x46, 0x38]) ||
      (starts([0x52, 0x49, 0x46, 0x46]) && starts([0x57, 0x45, 0x42, 0x50], 8)) || starts([0x42, 0x4D]);
  if (!ok) throw BgError('Use a PNG, JPEG, GIF, WebP or BMP image. Videos are not supported as backgrounds yet.');
  try {
    final buf = await ui.ImmutableBuffer.fromUint8List(b);
    final desc = await ui.ImageDescriptor.encoded(buf);
    final w = desc.width, h = desc.height;
    desc.dispose();
    buf.dispose();
    if (w <= 0 || h <= 0 || w > maxSide || h > maxSide) throw BgError('Image is ${w}x$h; the limit is ${maxSide}x$maxSide');
  } on BgError {
    rethrow;
  } catch (_) {
    throw BgError('That image could not be read (damaged or unsupported)');
  }
  return b;
}

/// Persists one spec per zone. Image bytes go to their own key so the
/// settings stay small; the largest image accepted here is 15 MB, but the
/// stored copy is capped at 6 MB to keep preferences healthy.
class BackgroundStore extends ChangeNotifier {
  BackgroundStore(this._prefs) {
    for (final z in BgZone.values) {
      Uint8List? img;
      try {
        final raw = _prefs.getString('bg.${z.name}.img');
        if (raw != null) img = base64Decode(raw);
        _specs[z] = BgSpec.fromJson(jsonDecode(_prefs.getString('bg.${z.name}') ?? 'null'), img);
      } catch (_) {
        _specs[z] = const BgSpec();
      }
    }
  }

  static const storedImageLimit = 6 * 1024 * 1024;
  final SharedPreferences _prefs;
  final Map<BgZone, BgSpec> _specs = {};
  BgSpec operator [](BgZone z) => _specs[z] ?? const BgSpec();

  void set(BgZone z, BgSpec s) {
    if (s.image != null && s.image!.length > storedImageLimit) throw BgError('Image is too large to keep (max 6 MB). Try a smaller copy.');
    final prev = _specs[z];
    _specs[z] = s;
    _prefs.setString('bg.${z.name}', jsonEncode(s.toJson()));
    if (s.image == null) {
      _prefs.remove('bg.${z.name}.img');
    } else if (!identical(prev?.image, s.image)) {
      _prefs.setString('bg.${z.name}.img', base64Encode(s.image!));
    }
    notifyListeners();
  }

  void reset(BgZone z) => set(z, const BgSpec());
}

/// Paints a zone's background behind [child]. Text protection is a scrim
/// in the theme's screen colour, so contrast follows the theme.
class ZoneBackground extends StatelessWidget {
  const ZoneBackground({super.key, required this.zone, required this.child, required this.scrimColor, this.artwork});
  final BgZone zone;
  final Widget child;
  final Color scrimColor;
  final Uint8List? artwork;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final store = s.maybe<BackgroundStore>();
    if (store == null) return child;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final b = store[zone];
        final bytes = b.kind == BgKind.image ? b.image : b.kind == BgKind.artwork ? artwork : null;
        final still = s.settings.reduceMotion || s.settings.lowPower || MediaQuery.disableAnimationsOf(context);
        final Widget? layer = switch (b.kind) {
          BgKind.none => null,
          BgKind.color => ColoredBox(color: b.color),
          BgKind.gradient => DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [b.color, b.color2]))),
          BgKind.image || BgKind.artwork => bytes == null
              ? null
              : (still ? _StillImage(bytes: bytes, fit: b.fit, align: b.align) : Image.memory(bytes, fit: b.fit, alignment: b.align, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox())),
        };
        if (layer == null) return child;
        final tint = b.brightness >= 0 ? Colors.white.withValues(alpha: b.brightness) : Colors.black.withValues(alpha: -b.brightness);
        return Stack(fit: StackFit.passthrough, children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: Opacity(
                opacity: b.opacity,
                child: Stack(fit: StackFit.expand, children: [layer, ColoredBox(color: tint)]),
              ),
            ),
          ),
          if (b.protection > 0) Positioned.fill(child: ColoredBox(color: scrimColor.withValues(alpha: b.protection))),
          child,
        ]);
      },
    );
  }
}

/// First frame only: used when reduced motion or low-power mode is on, so
/// animated GIFs do not animate.
class _StillImage extends StatefulWidget {
  const _StillImage({required this.bytes, required this.fit, required this.align});
  final Uint8List bytes;
  final BoxFit fit;
  final Alignment align;
  @override
  State<_StillImage> createState() => _StillImageState();
}

class _StillImageState extends State<_StillImage> {
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_StillImage old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes)) _load();
  }

  Future<void> _load() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final f = await codec.getNextFrame();
      codec.dispose();
      if (mounted) setState(() => _img = f.image);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => _img == null ? const SizedBox() : RawImage(image: _img, fit: widget.fit, alignment: widget.align);
}
