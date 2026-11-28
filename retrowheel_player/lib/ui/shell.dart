import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../nav/nav.dart';
import 'menus.dart' show appVersion;
import '../theme/wheel_theme.dart';
import 'widgets/click_wheel.dart';
import 'widgets/format.dart';
import 'expanded_panel.dart';
import 'glass.dart';

/// The device: a display above (or beside) a click wheel. Adapts to any
/// size from small phones to tablets, desktops, foldables and landscape.
class PlayerShell extends StatefulWidget {
  const PlayerShell({super.key});

  @override
  State<PlayerShell> createState() => _PlayerShellState();
}

class _PlayerShellState extends State<PlayerShell> {
  final FocusNode _focus = FocusNode(debugLabel: 'wheel-keys');
  bool? _wasFullscreen;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(AppServices s, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final nav = s.nav;
    // While typing in a field, only Escape (back) and arrows (move through
    // results) are wheel keys; everything else belongs to the text field.
    final typing = FocusManager.instance.primaryFocus?.context?.widget is EditableText;
    if (typing && k != LogicalKeyboardKey.escape && k != LogicalKeyboardKey.arrowDown && k != LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.ignored;
    }
    if (k == LogicalKeyboardKey.contextMenu ||
        ((k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) && HardwareKeyboard.instance.isShiftPressed)) {
      if (e is! KeyRepeatEvent) nav.centerLong();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowDown) {
      nav.rotate(1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      nav.rotate(-1);
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter || k == LogicalKeyboardKey.select) {
      if (e is KeyRepeatEvent) return KeyEventResult.handled;
      nav.center();
    } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.backspace || k == LogicalKeyboardKey.goBack) {
      if (e is KeyRepeatEvent) return KeyEventResult.handled;
      nav.back();
    } else if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.mediaPlayPause) {
      if (e is KeyRepeatEvent) return KeyEventResult.handled;
      s.playback.playPause();
    } else if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.mediaTrackNext) {
      e is KeyRepeatEvent ? s.playback.seekBy(const Duration(seconds: 5)) : s.playback.next();
    } else if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.mediaTrackPrevious) {
      e is KeyRepeatEvent ? s.playback.seekBy(const Duration(seconds: -5)) : s.playback.previous();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _syncSystemUi(bool fullscreen) {
    if (_wasFullscreen == fullscreen) return;
    _wasFullscreen = fullscreen;
    SystemChrome.setEnabledSystemUIMode(fullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    s.nav.licensesOpener = () => showLicensePage(context: context, applicationName: 'RetroWheel', applicationVersion: appVersion);
    return ListenableBuilder(
      listenable: s.nav,
      builder: (context, _) {
        final t = s.theme.theme;
        final nav = s.nav;
        _syncSystemUi(nav.fullscreen);
        final overlay = (t.systemBrightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: t.backdrop);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay,
          child: PopScope(
            canPop: !nav.canPop && !nav.fullscreen,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) nav.back();
            },
            child: Focus(
              focusNode: _focus,
              autofocus: true,
              onKeyEvent: (_, e) => _onKey(s, e),
              child: Builder(builder: (context) {
                final glass = GlassSpec.resolve(t,
                    enabled: s.settings.useGlass(
                        systemHighContrast: MediaQuery.highContrastOf(context), systemReduceMotion: MediaQuery.disableAnimationsOf(context)),
                    lowPower: s.settings.lowPower);
                return Scaffold(
                  backgroundColor: nav.fullscreen ? Colors.black : t.backdrop,
                  body: nav.fullscreen && s.playback.current?.isVideo == true && s.playback.canRenderVideo
                      ? const _FullscreenVideo()
                      : Stack(children: [
                          if (glass.enabled) Positioned.fill(child: GlassBackdrop(theme: t)),
                          SafeArea(
                            child: LayoutBuilder(builder: (context, box) {
                              final device = _Device(theme: t, glass: glass);
                              // iPad/desktop: optional library/player/queue panel
                              // beside the unchanged compact Classic device.
                              if (s.settings.expandedLayout && box.maxWidth >= 1000) {
                                return Row(children: [
                                  SizedBox(width: math.min(560, box.maxWidth * 0.4), child: device),
                                  Expanded(child: ExpandedPanel(glass: glass)),
                                ]);
                              }
                              return device;
                            }),
                          ),
                        ]),
                );
              }),
            ),
          ),
        );
      },
    );
  }
}

class _Device extends StatelessWidget {
  const _Device({required this.theme, required this.glass});
  final WheelTheme theme;
  final GlassSpec glass;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = theme;
    return LayoutBuilder(builder: (context, box) {
      final landscape = box.maxWidth > box.maxHeight * 1.15;
      // Keep proportions device-like on very large canvases (tablets/desktop).
      final maxW = landscape ? math.min(box.maxWidth, box.maxHeight * 1.9) : math.min(box.maxWidth, math.min(560.0, box.maxHeight * 0.68));
      final maxH = landscape ? box.maxHeight : math.min(box.maxHeight, maxW / 0.5);
      final pad = math.max(10.0, math.min(maxW, maxH) * 0.035);
      final wheel = ClickWheel(
        theme: t,
        clicker: s.theme.clicker,
        haptics: s.theme.haptics,
        onRotate: s.nav.rotate,
        onCenter: s.nav.center,
        onCenterLong: s.nav.centerLong,
        onMenu: s.nav.back,
        onNext: s.playback.next,
        onPrevious: s.playback.previous,
        onPlayPause: s.playback.playPause,
        onSeekHold: (dir) => s.playback.seekBy(Duration(seconds: 5 * dir)),
        surfaceAlpha: glass.enabled ? glass.wheelAlpha : 1.0,
      );
      final screen = _Screen(theme: t, glass: glass);
      final radius = BorderRadius.circular(pad * 2.4);
      Widget body(Widget child) => glass.enabled
          ? Container(
              width: maxW,
              height: maxH,
              margin: EdgeInsets.all(math.min(12, pad)),
              decoration: BoxDecoration(borderRadius: radius, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 12))]),
              child: GlassSurface(spec: glass, color: t.body, alpha: glass.bodyAlpha, radius: radius, padding: EdgeInsets.all(pad), child: child),
            )
          : Container(
              width: maxW,
              height: maxH,
              margin: EdgeInsets.all(math.min(12, pad)),
              padding: EdgeInsets.all(pad),
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: t.glossy ? [Color.lerp(t.body, Colors.white, 0.12)!, t.body, t.bodyShade] : [t.body, t.body],
                  stops: t.glossy ? const [0, 0.45, 1] : null,
                ),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 10))],
              ),
              child: child,
            );
      return Center(
        child: body(
          landscape
              ? Row(children: [
                  Expanded(child: screen),
                  SizedBox(width: pad * 1.2),
                  SizedBox(
                    width: math.min(maxH - pad * 2, (maxW - pad * 2) * 0.45),
                    child: Center(child: AspectRatio(aspectRatio: 1, child: wheel)),
                  ),
                ])
              : LayoutBuilder(builder: (context, inner) {
                  final wheelSize = math.min(inner.maxWidth * 0.86, inner.maxHeight * 0.46);
                  return Column(children: [
                    Expanded(child: screen),
                    SizedBox(height: pad * 1.2),
                    SizedBox(
                      height: wheelSize + pad * 0.6,
                      child: Center(child: SizedBox.square(dimension: wheelSize, child: wheel)),
                    ),
                  ]);
                }),
        ),
      );
    });
  }
}

class _Screen extends StatelessWidget {
  const _Screen({required this.theme, required this.glass});
  final WheelTheme theme;
  final GlassSpec glass;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = theme;
    final page = s.nav.top;
    return Container(
      decoration: BoxDecoration(
        color: glass.enabled ? Colors.white.withValues(alpha: 0.18) : Color.lerp(t.bodyShade, Colors.black, 0.35),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(3),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: GlassSurface(
          spec: glass,
          color: t.screen,
          radius: BorderRadius.circular(9),
          child: Column(children: [
            _StatusBar(title: page.title),
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: (s.settings.reduceMotion || MediaQuery.disableAnimationsOf(context))
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(anim),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(key: ObjectKey(page), child: page.build(context)),
                  ),
                ),
                if (s.nav.toastMessage != null) _Toast(message: s.nav.toastMessage!),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final pb = s.playback;
    return LayoutBuilder(builder: (context, box) {
      final h = (box.maxWidth * 0.08).clamp(24.0, 36.0);
      final fg = t.screenText;
      return Container(
        height: h,
        padding: EdgeInsets.symmetric(horizontal: h * 0.3),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(t.screen, Colors.white, 0.25)!, Color.lerp(t.screen, Colors.black, 0.08)!],
          ),
          border: Border(bottom: BorderSide(color: fg.withValues(alpha: 0.25))),
        ),
        child: Row(children: [
          SizedBox(
            width: h * 1.6,
            child: pb.hasMedia
                ? Icon(pb.playing ? Icons.play_arrow_rounded : Icons.pause_rounded, size: h * 0.6, color: fg)
                : null,
          ),
          Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: h * 0.52)),
          ),
          SizedBox(
            width: h * 1.6,
            child: Align(
              alignment: Alignment.centerRight,
              child: s.library.busy
                  ? SizedBox.square(dimension: h * 0.45, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
                  : pb.shuffle
                      ? Icon(Icons.shuffle_rounded, size: h * 0.5, color: fg)
                      : null,
            ),
          ),
        ]),
      );
    });
  }
}

class _Toast extends StatelessWidget {
  const _Toast({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).theme.theme;
    return Positioned(
      left: 8,
      right: 8,
      bottom: 8,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: t.screenText.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(message, textAlign: TextAlign.center, style: TextStyle(color: t.screen, fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

/// Edge-to-edge video with tap-to-reveal controls.
class _FullscreenVideo extends StatefulWidget {
  const _FullscreenVideo();

  @override
  State<_FullscreenVideo> createState() => _FullscreenVideoState();
}

class _FullscreenVideoState extends State<_FullscreenVideo> {
  bool _controls = true;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final pb = s.playback;
    final cur = pb.current!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _controls = !_controls),
      onDoubleTapDown: (d) {
        final w = MediaQuery.sizeOf(context).width;
        pb.seekBy(Duration(seconds: d.localPosition.dx < w / 2 ? -10 : 10));
      },
      child: Stack(children: [
        Positioned.fill(child: Video(controller: pb.videoController, controls: NoVideoControls, fill: Colors.black)),
        if (_controls)
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0xAA000000)],
                  stops: [0, 0.2, 0.7, 1],
                ),
              ),
              child: SafeArea(
                child: Column(children: [
                  Row(children: [
                    IconButton(
                      tooltip: 'Exit fullscreen',
                      onPressed: () => s.nav.setFullscreen(false),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                    Expanded(
                      child: Text(cur.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16)),
                    ),
                  ]),
                  const Spacer(),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    IconButton(iconSize: 36, onPressed: pb.previous, icon: const Icon(Icons.skip_previous_rounded, color: Colors.white)),
                    IconButton(iconSize: 36, onPressed: () => pb.seekBy(const Duration(seconds: -10)),
                        icon: const Icon(Icons.replay_10_rounded, color: Colors.white)),
                    IconButton(
                      iconSize: 52,
                      onPressed: pb.playPause,
                      icon: Icon(pb.playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: Colors.white),
                    ),
                    IconButton(iconSize: 36, onPressed: () => pb.seekBy(const Duration(seconds: 10)),
                        icon: const Icon(Icons.forward_10_rounded, color: Colors.white)),
                    IconButton(iconSize: 36, onPressed: pb.next, icon: const Icon(Icons.skip_next_rounded, color: Colors.white)),
                  ]),
                  ValueListenableBuilder<Duration>(
                    valueListenable: pb.position,
                    builder: (context, pos, _) {
                      final total = pb.duration.inMilliseconds.toDouble();
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(children: [
                          Text(formatDuration(pos), style: const TextStyle(color: Colors.white)),
                          Expanded(
                            child: Slider(
                              value: total <= 0 ? 0 : pos.inMilliseconds.clamp(0, total).toDouble(),
                              max: total <= 0 ? 1 : total,
                              onChanged: total <= 0 ? null : (v) => pb.seek(Duration(milliseconds: v.round())),
                            ),
                          ),
                          Text(formatDuration(pb.duration), style: const TextStyle(color: Colors.white)),
                        ]),
                      );
                    },
                  ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

