import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/wheel_theme.dart';

/// Contrast ratio per WCAG 2.x.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Smallest surface opacity that keeps [text] readable (≥ [target]) over
/// the worst plausible backdrops (black, white and the theme backdrop).
/// Translucency never wins over legibility.
double contrastSafeAlpha(Color surface, Color text, Color backdrop, {double minAlpha = 0.55, double target = 4.5}) {
  for (var a = minAlpha; a < 1.0; a += 0.02) {
    final ok = [Colors.black, Colors.white, backdrop].every((bg) => contrast(text, Color.lerp(bg, surface.withValues(alpha: 1), a)!) >= target);
    if (ok) return a;
  }
  return 1.0;
}

/// Resolved glass parameters for the current theme and device state.
class GlassSpec {
  GlassSpec._(this.enabled, this.blur, this.screenAlpha, this.bodyAlpha, this.wheelAlpha);

  factory GlassSpec.resolve(WheelTheme t, {required bool enabled, required bool lowPower}) {
    if (!enabled) return GlassSpec._(false, 0, 1, 1, 1);
    // Body/wheel carry no small text: they can be more translucent.
    final screenAlpha = contrastSafeAlpha(t.screen, t.screenText, t.backdrop);
    final highlightAlpha = contrastSafeAlpha(t.highlight, t.highlightText, t.screen, minAlpha: 0.7);
    return GlassSpec._(true, lowPower ? 6 : 18, screenAlpha < highlightAlpha ? highlightAlpha : screenAlpha, 0.5, 0.62);
  }

  final bool enabled;
  final double blur;
  final double screenAlpha;
  final double bodyAlpha;
  final double wheelAlpha;
}

/// Translucent, blurred surface with a hairline border and soft highlight.
/// Falls back to an opaque surface when glass is off.
class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.spec, required this.color, required this.radius, required this.child, this.alpha, this.padding});

  final GlassSpec spec;
  final Color color;
  final BorderRadius radius;
  final Widget child;
  final double? alpha;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    if (!spec.enabled) return Container(padding: padding, decoration: BoxDecoration(color: color, borderRadius: radius), child: child);
    final a = alpha ?? spec.screenAlpha;
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: spec.blur, sigmaY: spec.blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            color: color.withValues(alpha: a),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(color, Colors.white, 0.18)!.withValues(alpha: a), color.withValues(alpha: a)],
            ),
          ),
          // Hairline painted on top so it never changes layout.
          foregroundDecoration: BoxDecoration(borderRadius: radius, border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1)),
          child: child,
        ),
      ),
    );
  }
}
