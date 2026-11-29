import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings.dart';
import '../nav/nav.dart';

/// Whether the indicator may move right now: only while playing, and never
/// with reduced motion (app or system), low-power effects, or while the
/// app is in the background (TickerMode).
bool indicatorAnimates(BuildContext context, AppServices s) =>
    s.playback.playing && !s.settings.reduceMotion && !s.settings.lowPower && !MediaQuery.disableAnimationsOf(context);

/// The playback indicator ("Visualizer"). It shows that sound is playing;
/// it is NOT a spectrum or level meter. RetroWheel does not analyse the
/// audio signal on any platform (and never uses the microphone), so the
/// bars follow a fixed rhythm while playing and freeze when paused.
class PlaybackIndicator extends StatefulWidget {
  const PlaybackIndicator({super.key, required this.color, required this.animate, this.bars = 4, this.paused = false});
  final Color color;
  final bool animate;
  final bool paused;
  final int bars;

  @override
  State<PlaybackIndicator> createState() => _PlaybackIndicatorState();
}

class _PlaybackIndicatorState extends State<PlaybackIndicator> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _t = Duration.zero;
  Duration _drawn = Duration.zero;

  void _tick(Duration d) {
    _t = d;
    // ~15 frames a second is plenty for an indicator and saves battery.
    if ((d - _drawn).inMilliseconds >= 66) {
      _drawn = d;
      setState(() {});
    }
  }

  void _sync() {
    if (widget.animate && !_ticker.isActive) _ticker.start();
    if (!widget.animate && _ticker.isActive) _ticker.stop();
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PlaybackIndicator old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  static List<double> heights(int n, double seconds, {required bool moving, required bool paused}) =>
      PlaybackIndicatorHeights.of(n, seconds, moving: moving, paused: paused);

  @override
  Widget build(BuildContext context) {
    final h = heights(widget.bars, _t.inMicroseconds / 1e6, moving: widget.animate, paused: widget.paused);
    return CustomPaint(painter: _BarsPainter(h, widget.color), size: Size.infinite);
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.h, this.color);
  final List<double> h;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final n = h.length;
    final gap = size.width / (n * 3 - 1);
    final w = gap * 2;
    final p = Paint()..color = color;
    for (var i = 0; i < n; i++) {
      final bh = size.height * h[i];
      final x = i * (w + gap);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - bh, w, bh), Radius.circular(w * 0.3)), p);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.color != color || !_same(old.h, h);
  static bool _same(List<double> a, List<double> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return a.length == b.length;
  }
}

/// Why the bars are standing still right now, in words (null = moving).
String? indicatorStillReason(AppServices s) {
  final st = s.settings;
  if (!s.playback.hasMedia) return 'nothing is loaded';
  if (!s.playback.playing) return 'playback is paused';
  if (st.simpleMode) return 'Simple Mode is on';
  if (st.userReduceMotion) return 'Reduce Motion is on (Settings › Accessibility)';
  if (st.lowPower) return 'Low-Power Effects is on (Settings › Appearance)';
  if (st.systemReduceMotion) return "the device's \"Remove animations\" (reduce motion) setting is on";
  return null;
}

/// Text for the indicator's screen-reader label (state, not animation).
String indicatorLabel(AppServices s) => s.playback.playing ? 'Playing. Open Now Playing' : 'Paused. Open Now Playing';

bool indicatorShown(AppServices s) => s.settings.indicator != IndicatorStyle.off && s.playback.hasMedia;

/// Bar heights in 0..1. Frozen (static) heights when not animating.
class PlaybackIndicatorHeights {
  static List<double> of(int n, double seconds, {required bool moving, bool paused = false}) => [
        for (var i = 0; i < n; i++)
          paused
              ? 0.22
              : moving
                  ? 0.3 + 0.7 * (0.5 + 0.5 * math.sin(seconds * (5.1 + i * 1.7) + i * 1.3)).abs()
                  : const [0.55, 0.85, 0.4, 0.7, 0.5, 0.9, 0.35, 0.65][i % 8],
      ];
  static List<double> at(double seconds, {required bool moving}) => of(4, seconds, moving: moving);
}
