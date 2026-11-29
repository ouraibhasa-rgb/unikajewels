import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../library/track.dart';
import '../../nav/nav.dart';
import '../../player/playback_controller.dart';
import '../../core/personal_text.dart';
import '../../core/settings.dart';
import '../music_pages.dart' show nowPlayingOptions;
import '../player_modes.dart' show routeOf;
import '../playback_indicator.dart';
import '../widgets/fit_box.dart';
import '../widgets/format.dart';

enum WheelMode { volume, scrub }

/// Now Playing for both songs and videos. The wheel adjusts volume; press
/// the center button to switch it to scrubbing (or fullscreen for video).
class NowPlayingPage extends WheelPage {
  @override
  String get title => 'Now Playing';

  WheelMode mode = WheelMode.volume;
  DateTime _lastAdjust = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _hideTimer;

  /// Volume / seek overlay is shown briefly after each wheel movement.
  bool get overlayVisible => DateTime.now().difference(_lastAdjust) < const Duration(milliseconds: 1600);

  PlaybackController get _pb => services.playback;

  void _touch() {
    _lastAdjust = DateTime.now();
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 1700), nav.refresh);
  }

  @override
  void onRotate(int steps) {
    if (!_pb.hasMedia) return;
    _touch();
    if (mode == WheelMode.volume) {
      _pb.setVolume(_pb.volume + steps * 2.5);
    } else {
      final total = _pb.duration.inMilliseconds;
      // ~1/120th of the track per tick, at least 2 seconds.
      final stepMs = (total / 120).clamp(2000, 15000).round();
      _pb.seekBy(Duration(milliseconds: stepMs * steps));
    }
  }

  @override
  void onCenter() {
    final cur = _pb.current;
    if (cur != null && cur.isVideo) {
      nav.setFullscreen(true);
      return;
    }
    mode = mode == WheelMode.volume ? WheelMode.scrub : WheelMode.volume;
    _touch();
  }

  /// Long-press center: Now Playing options (favorite, add to playlist,
  /// lyrics, up next, sleep timer). Same gesture as on every list item.
  @override
  void onCenterLong() {
    if (_pb.current == null) return;
    nav.push(nowPlayingOptions());
  }

  @override
  bool onMenu() {
    // First MENU press leaves scrub mode, like the original interaction model.
    if (mode == WheelMode.scrub) {
      mode = WheelMode.volume;
      return true;
    }
    _hideTimer?.cancel();
    return false;
  }

  @override
  Widget build(BuildContext context) => _NowPlayingView(page: this);
}

class _NowPlayingView extends StatelessWidget {
  const _NowPlayingView({required this.page});
  final NowPlayingPage page;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final pb = s.playback;
    final cur = pb.current;
    if (cur == null) {
      final sig = s.maybe<PersonalText>()?[PersonalField.signature] ?? '';
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Nothing playing', style: TextStyle(color: t.screenText.withValues(alpha: 0.7))),
          if (sig.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(sig, textAlign: TextAlign.center, style: TextStyle(color: t.screenText.withValues(alpha: 0.5), fontStyle: FontStyle.italic, fontSize: 12)),
            ),
        ]),
      );
    }
    final spoken = pb.isSpoken?.call(cur) ?? false;
    final route = routeOf(s, cur);
    return LayoutBuilder(builder: (context, box) {
      final base = (box.maxHeight / 11).clamp(9.0, 22.0).toDouble();
      final text = TextStyle(color: t.screenText, fontSize: base);
      final dim = text.copyWith(color: t.screenText.withValues(alpha: 0.7), fontSize: base * 0.9);
      final wide = box.maxWidth > box.maxHeight * 1.25;

      final info = Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: cur.isVideo ? CrossAxisAlignment.center : (wide ? CrossAxisAlignment.start : CrossAxisAlignment.center),
        children: [
          Text('${pb.index + 1} of ${pb.queue.length}', style: dim),
          SizedBox(height: base * 0.4),
          Text(cur.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: text.copyWith(fontWeight: FontWeight.w700, fontSize: base * 1.1)),
          if (!cur.isVideo) ...[
            Text(cur.displayArtist, maxLines: 1, overflow: TextOverflow.ellipsis, style: dim),
            Text(spoken ? 'Book: ${cur.displayAlbum}' : cur.displayAlbum, maxLines: 1, overflow: TextOverflow.ellipsis, style: dim),
          ],
          Text(route.stored == route.plays ? 'Plays on ${route.plays}' : 'Plays on ${route.plays} · from ${route.stored}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: dim.copyWith(fontSize: base * 0.7)),
          if (pb.error != null)
            Padding(
              padding: EdgeInsets.only(top: base * 0.3),
              child: Text("Can't play this file", style: dim.copyWith(color: t.accent)),
            ),
        ],
      );

      final Widget visual = cur.isVideo && pb.canRenderVideo
          ? ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: GestureDetector(
                onTap: () => s.nav.setFullscreen(true),
                child: Video(
                  controller: pb.videoController,
                  controls: NoVideoControls,
                  fill: Colors.black,
                ),
              ),
            )
          : cur.isVideo
              ? const ColoredBox(color: Colors.black, child: SizedBox.expand())
              : TrackArtwork(track: cur, size: wide ? box.maxHeight * 0.6 : (box.maxHeight * 0.42).clamp(0.0, box.maxWidth * 0.62));

      final innerH = box.maxHeight - base * 0.9;
      final Widget top = cur.isVideo
          ? SizedBox(height: innerH * 0.56, width: double.infinity, child: visual)
          : wide
              ? Row(children: [visual, SizedBox(width: base), Expanded(child: info)])
              : Column(mainAxisSize: MainAxisSize.min, children: [visual, SizedBox(height: base * 0.4), info]);
      // Everything sits in one column that scales down if it cannot fit
      // (tiny screens, landscape phones, 200% accessibility text).
      return Padding(
        padding: EdgeInsets.fromLTRB(base * 0.8, base * 0.5, base * 0.8, base * 0.4),
        child: FitBox(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            top,
            if (cur.isVideo) ...[SizedBox(height: base * 0.3), info],
            if (s.settings.indicator == IndicatorStyle.full) ...[
              SizedBox(height: base * 0.4),
              Semantics(
                label: pb.playing ? 'Playing' : 'Paused',
                excludeSemantics: true,
                child: SizedBox(
                  width: base * 7,
                  height: base * 1.3,
                  child: PlaybackIndicator(color: t.accent, bars: 8, animate: indicatorAnimates(context, s), paused: !pb.playing),
                ),
              ),
            ],
            SizedBox(height: base * 0.5),
            _StatusIcons(base: base),
            SizedBox(height: base * 0.25),
            _WheelModeLabel(page: page, base: base, video: cur.isVideo),
            _Progress(page: page, base: base),
          ]),
        ),
      );
    });
  }
}

/// Always-visible note of what the wheel does here; centre switches it.
class _WheelModeLabel extends StatelessWidget {
  const _WheelModeLabel({required this.page, required this.base, required this.video});
  final NowPlayingPage page;
  final double base;
  final bool video;

  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).theme.theme;
    final seek = page.mode == WheelMode.scrub;
    final text = seek ? 'Wheel: Seek' : 'Wheel: Volume';
    final hint = video ? 'Centre: full screen' : (seek ? 'Centre: volume' : 'Centre: seek');
    return Semantics(
      liveRegion: true,
      label: '$text. $hint',
      excludeSemantics: true,
      child: Container(
        margin: EdgeInsets.only(bottom: base * 0.15),
        padding: EdgeInsets.symmetric(horizontal: base * 0.5, vertical: base * 0.1),
        decoration: BoxDecoration(
          color: seek ? t.accent.withValues(alpha: 0.18) : null,
          borderRadius: BorderRadius.circular(base),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(seek ? Icons.fast_forward_rounded : Icons.volume_up_rounded, size: base * 0.75, color: seek ? t.accent : t.screenText.withValues(alpha: 0.7)),
          SizedBox(width: base * 0.3),
          Flexible(
            child: Text('$text · $hint', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.screenText.withValues(alpha: 0.8), fontSize: base * 0.68, fontWeight: seek ? FontWeight.w700 : FontWeight.w500)),
          ),
        ]),
      ),
    );
  }
}

class _StatusIcons extends StatelessWidget {
  const _StatusIcons({required this.base});
  final double base;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final pb = s.playback;
    final cur = pb.current!;
    Widget btn(IconData icon, bool active, String label, VoidCallback onTap) => Semantics(
          button: true,
          label: label,
          child: InkResponse(
            onTap: () {
              onTap();
              s.nav.refresh();
            },
            radius: base * 1.2,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: base * 0.6),
              child: Icon(icon, size: base * 1.15, color: active ? t.accent : t.screenText.withValues(alpha: 0.35)),
            ),
          ),
        );
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      btn(Icons.shuffle_rounded, pb.shuffle, 'Shuffle', pb.toggleShuffle),
      btn(pb.repeat == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded, pb.repeat != LoopMode.off,
          'Repeat', pb.cycleRepeat),
      btn(s.library.isFavorite(cur) ? Icons.favorite_rounded : Icons.favorite_border_rounded, s.library.isFavorite(cur),
          'Favorite', () => s.library.toggleFavorite(cur)),
    ]);
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.page, required this.base});
  final NowPlayingPage page;
  final double base;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final pb = s.playback;
    final showVolume = page.mode == WheelMode.volume && page.overlayVisible;
    final scrub = page.mode == WheelMode.scrub;
    return ValueListenableBuilder<Duration>(
      valueListenable: pb.position,
      builder: (context, pos, _) {
        final total = pb.duration;
        final frac = showVolume
            ? pb.volume / 100
            : (total.inMilliseconds == 0 ? 0.0 : (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0));
        final style = TextStyle(color: t.screenText.withValues(alpha: 0.8), fontSize: base * 0.8,
            fontFeatures: const [FontFeature.tabularFigures()]);
        return Row(children: [
          SizedBox(
            width: base * 3.2,
            child: showVolume
                ? Icon(Icons.volume_mute_rounded, size: base, color: t.screenText)
                : Text(formatDuration(pos), style: style),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              void seekTo(double dx) {
                if (total == Duration.zero) return;
                final f = (dx / box.maxWidth).clamp(0.0, 1.0);
                pb.seek(Duration(milliseconds: (total.inMilliseconds * f).round()));
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: showVolume ? null : (d) => seekTo(d.localPosition.dx),
                onHorizontalDragUpdate: showVolume ? null : (d) => seekTo(d.localPosition.dx),
                child: SizedBox(
                  height: base * 1.4,
                  child: Center(
                    child: Container(
                      key: const ValueKey('progress-track'),
                      // Full width: the empty part of the track must show too.
                      width: double.infinity,
                      height: base * (scrub ? 0.8 : 0.6),
                      decoration: BoxDecoration(
                        border: Border.all(color: t.screenText.withValues(alpha: 0.5)),
                        borderRadius: BorderRadius.circular(base),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: frac,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(base),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color.lerp(t.accent, Colors.white, 0.3)!, t.accent],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          SizedBox(
            width: base * 3.2,
            child: showVolume
                ? Align(alignment: Alignment.centerRight, child: Icon(Icons.volume_up_rounded, size: base, color: t.screenText))
                : Text(total == Duration.zero ? '--:--' : '-${formatDuration(total - pos)}',
                    style: style, textAlign: TextAlign.right),
          ),
        ]);
      },
    );
  }
}

class TrackArtwork extends StatefulWidget {
  const TrackArtwork({super.key, required this.track, required this.size});
  final Track track;
  final double size;

  @override
  State<TrackArtwork> createState() => _ArtworkState();
}

class _ArtworkState extends State<TrackArtwork> {
  static final Map<String, Uint8List?> _cache = {};
  Uint8List? _bytes;
  String? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(TrackArtwork old) {
    super.didUpdateWidget(old);
    if (old.track.uri != widget.track.uri) _load();
  }

  Future<void> _load() async {
    final uri = widget.track.uri;
    if (_loadedFor == uri) return;
    _loadedFor = uri;
    if (_cache.containsKey(uri)) {
      setState(() => _bytes = _cache[uri]);
      return;
    }
    setState(() => _bytes = null);
    final lib = AppScope.of(context).library;
    final bytes = await lib.artworkFor(widget.track);
    if (_cache.length > 40) _cache.remove(_cache.keys.first);
    _cache[uri] = bytes;
    if (mounted && _loadedFor == uri) setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).theme.theme;
    final size = widget.size;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.06),
        boxShadow: size < 40 ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: size * 0.08, offset: Offset(0, size * 0.03))],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [t.accent, Color.lerp(t.accent, Colors.black, 0.45)!],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: _bytes != null
          ? Image.memory(_bytes!, fit: BoxFit.cover, gaplessPlayback: true,
              errorBuilder: (_, _, _) => _placeholder(size))
          : _placeholder(size),
    );
  }

  Widget _placeholder(double size) => Center(child: Icon(widget.track.isVideo ? Icons.movie_rounded : Icons.music_note_rounded, size: size * 0.5, color: Colors.white.withValues(alpha: 0.9)));
}
