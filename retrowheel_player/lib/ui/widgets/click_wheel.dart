import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../theme/wheel_theme.dart';

/// Touch-sensitive rotary wheel with four edge buttons and a center button.
///
/// Circular drags emit discrete [onRotate] ticks (one per [ticksPerTurn]th of
/// a revolution, with acceleration on fast spins). Taps are mapped by region.
class ClickWheel extends StatefulWidget {
  const ClickWheel({
    super.key,
    required this.theme,
    required this.onRotate,
    required this.onCenter,
    required this.onMenu,
    required this.onNext,
    required this.onPrevious,
    required this.onPlayPause,
    this.onCenterLong,
    this.onSeekHold,
    this.clicker = true,
    this.haptics = true,
    this.ticksPerTurn = 24,
    this.surfaceAlpha = 1.0,
  });

  /// < 1 for the Glass appearance (labels stay fully opaque).
  final double surfaceAlpha;

  final WheelTheme theme;
  final ValueChanged<int> onRotate;
  final VoidCallback onCenter;
  final VoidCallback? onCenterLong;
  final VoidCallback onMenu;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onPlayPause;

  /// Called repeatedly while ⏮/⏭ are held: -1 rewinds, +1 fast-forwards.
  final ValueChanged<int>? onSeekHold;
  final bool clicker;
  final bool haptics;
  final int ticksPerTurn;

  @override
  State<ClickWheel> createState() => ClickWheelState();
}

enum WheelZone { center, menu, next, playPause, previous }

/// Pure geometry, unit-tested separately.
class WheelMath {
  WheelMath._();

  /// Fraction of the radius occupied by the center button.
  static const centerRatio = 0.36;

  static WheelZone zoneFor(Offset local, double size) {
    final c = Offset(size / 2, size / 2);
    final d = local - c;
    if (d.distance <= size / 2 * centerRatio) return WheelZone.center;
    // Angle with 0 at 12 o'clock, increasing clockwise.
    final a = (math.atan2(d.dx, -d.dy) + 2 * math.pi) % (2 * math.pi);
    const q = math.pi / 4;
    if (a < q || a >= 7 * q) return WheelZone.menu;
    if (a < 3 * q) return WheelZone.next;
    if (a < 5 * q) return WheelZone.playPause;
    return WheelZone.previous;
  }

  /// Signed shortest angular difference in (-pi, pi].
  static double delta(double from, double to) {
    var d = to - from;
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d <= -math.pi) {
      d += 2 * math.pi;
    }
    return d;
  }

  static double angleOf(Offset local, double size) =>
      math.atan2(local.dy - size / 2, local.dx - size / 2);
}

class ClickWheelState extends State<ClickWheel> {
  double? _lastAngle;
  double _accum = 0;
  double _size = 1;
  bool _dragged = false;
  DateTime _lastTick = DateTime.fromMillisecondsSinceEpoch(0);
  WheelZone? _pressed;
  Timer? _holdTimer;

  double get _step => 2 * math.pi / widget.ticksPerTurn;

  void _feedback({bool strong = false}) {
    if (widget.haptics) {
      strong ? HapticFeedback.lightImpact() : HapticFeedback.selectionClick();
    }
    if (widget.clicker) SystemSound.play(SystemSoundType.click);
  }

  Offset? _downPos;
  Offset? _lastPos;

  void _onPanDown(DragDownDetails d) {
    _downPos = d.localPosition;
    _lastPos = d.localPosition;
  }

  void _onPanStart(DragStartDetails d) {
    _lastAngle = WheelMath.angleOf(d.localPosition, _size);
    _accum = 0;
    _dragged = false;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    _lastPos = d.localPosition;
    final p = d.localPosition - Offset(_size / 2, _size / 2);
    // Ignore jitter right at the hub where the angle is meaningless.
    if (p.distance < _size * 0.08) return;
    final a = WheelMath.angleOf(d.localPosition, _size);
    final last = _lastAngle ?? a;
    _accum += WheelMath.delta(last, a);
    _lastAngle = a;
    while (_accum.abs() >= _step) {
      final dir = _accum > 0 ? 1 : -1;
      _accum -= dir * _step;
      final now = DateTime.now();
      final gap = now.difference(_lastTick).inMilliseconds;
      _lastTick = now;
      // Spin fast to fly through long lists.
      final mult = gap < 22 ? 4 : (gap < 45 ? 2 : 1);
      _dragged = true;
      _feedback();
      widget.onRotate(dir * mult);
    }
  }

  void _onPanEnd(DragEndDetails d) {
    _lastAngle = null;
    _accum = 0;
    // A click whose pointer moved a few pixels (common with mice and
    // trackpads) starts a "pan" and cancels the tap. If the wheel never
    // turned a notch and the pointer barely moved, it was a press.
    final down = _downPos, last = _lastPos;
    if (!_dragged && down != null && last != null && (last - down).distance < 18) {
      _tap(WheelMath.zoneFor(down, _size));
    }
    _downPos = _lastPos = null;
    _dragged = false;
    if (_pressed != null) setState(() => _pressed = null);
  }

  void _tap(WheelZone z) {
    _feedback(strong: true);
    switch (z) {
      case WheelZone.center:
        widget.onCenter();
      case WheelZone.menu:
        widget.onMenu();
      case WheelZone.next:
        widget.onNext();
      case WheelZone.playPause:
        widget.onPlayPause();
      case WheelZone.previous:
        widget.onPrevious();
    }
  }

  void _onLongPressStart(LongPressStartDetails d) {
    final z = WheelMath.zoneFor(d.localPosition, _size);
    setState(() => _pressed = z);
    if (z == WheelZone.center && widget.onCenterLong != null) {
      _feedback(strong: true);
      widget.onCenterLong!();
    } else if ((z == WheelZone.next || z == WheelZone.previous) && widget.onSeekHold != null) {
      final dir = z == WheelZone.next ? 1 : -1;
      widget.onSeekHold!(dir);
      _holdTimer = Timer.periodic(const Duration(milliseconds: 280), (_) => widget.onSeekHold!(dir));
    } else {
      _tap(z);
    }
  }

  void _endPress() {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_pressed != null) setState(() => _pressed = null);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final a = widget.surfaceAlpha;
    final wheelColor = t.wheel.withValues(alpha: a);
    final centerColor = t.center.withValues(alpha: a < 1 ? (a + 0.2).clamp(0.0, 1.0) : 1.0);
    return LayoutBuilder(builder: (context, box) {
      _size = math.min(box.maxWidth, box.maxHeight);
      final s = _size;
      // Glass: keep wheel symbols ≥ 3:1 against the translucent ring
      // (WCAG non-text contrast). Classic keeps the theme's own colour.
      final label = a < 1 ? _readableLabel(t.wheelLabel, Color.lerp(Colors.white, t.wheel, a)!) : t.wheelLabel;
      final iconSize = s * 0.085;
      return Semantics(
        label: 'Click wheel. Drag in a circle to scroll.',
        child: SizedBox(
          width: s,
          height: s,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: _onPanDown,
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            onTapDown: (d) => setState(() => _pressed = WheelMath.zoneFor(d.localPosition, s)),
            onTapCancel: _endPress,
            onTapUp: (d) {
              _endPress();
              if (!_dragged) _tap(WheelMath.zoneFor(d.localPosition, s));
              _dragged = false;
            },
            onLongPressStart: _onLongPressStart,
            onLongPressEnd: (_) => _endPress(),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Wheel ring.
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: wheelColor,
                    gradient: t.glossy
                        ? RadialGradient(
                            center: const Alignment(0, -0.35),
                            radius: 0.95,
                            colors: [Color.lerp(t.wheel, Colors.white, 0.18)!.withValues(alpha: a), wheelColor, Color.lerp(t.wheel, Colors.black, 0.10)!.withValues(alpha: a)],
                            stops: const [0, 0.6, 1],
                          )
                        : null,
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: s * 0.05, offset: Offset(0, s * 0.015)),
                    ],
                    border: Border.all(color: Color.lerp(t.wheel, Colors.black, 0.14)!, width: 1),
                  ),
                ),
                if (_pressed != null && _pressed != WheelZone.center) _PressGlow(zone: _pressed!, color: t.accent),
                Positioned(top: s * 0.065, child: _Label(text: 'MENU', color: label, size: s * 0.062)),
                Positioned(right: s * 0.07, child: Icon(Icons.fast_forward_rounded, color: label, size: iconSize, semanticLabel: 'Next')),
                Positioned(left: s * 0.07, child: Icon(Icons.fast_rewind_rounded, color: label, size: iconSize, semanticLabel: 'Previous')),
                Positioned(
                  bottom: s * 0.06,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.play_arrow_rounded, color: label, size: iconSize * 0.85, semanticLabel: 'Play pause'),
                    Icon(Icons.pause_rounded, color: label, size: iconSize * 0.75),
                  ]),
                ),
                // Center button.
                AnimatedContainer(
                  duration: const Duration(milliseconds: 80),
                  width: s * WheelMath.centerRatio,
                  height: s * WheelMath.centerRatio,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _pressed == WheelZone.center ? Color.lerp(centerColor, Colors.black, 0.12) : centerColor,
                    gradient: t.glossy && _pressed != WheelZone.center
                        ? LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color.lerp(t.center, Colors.white, 0.22)!.withValues(alpha: centerColor.a), Color.lerp(t.center, Colors.black, 0.06)!.withValues(alpha: centerColor.a)],
                          )
                        : null,
                    border: Border.all(color: Color.lerp(t.wheel, Colors.black, 0.18)!, width: 1),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 3, offset: const Offset(0, 1))],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

Color _readableLabel(Color label, Color bg) {
  double contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
  }

  var c = label;
  final darken = bg.computeLuminance() > 0.4;
  for (var i = 0; i < 20 && contrast(c, bg) < 3.0; i++) {
    c = Color.lerp(c, darken ? Colors.black : Colors.white, 0.12)!;
  }
  return c;
}

class _Label extends StatelessWidget {
  const _Label({required this.text, required this.color, required this.size});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w700, letterSpacing: size * 0.12),
      );
}

class _PressGlow extends StatelessWidget {
  const _PressGlow({required this.zone, required this.color});
  final WheelZone zone;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final align = switch (zone) {
      WheelZone.menu => Alignment.topCenter,
      WheelZone.next => Alignment.centerRight,
      WheelZone.playPause => Alignment.bottomCenter,
      WheelZone.previous => Alignment.centerLeft,
      WheelZone.center => Alignment.center,
    };
    return IgnorePointer(
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: align,
            radius: 0.7,
            colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
