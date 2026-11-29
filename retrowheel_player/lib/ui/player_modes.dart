import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/platform_info.dart';
import '../devices/device_api.dart';
import '../library/library_controller.dart' show ContentType;
import '../library/track.dart';
import '../nav/nav.dart';
import '../player/system_media.dart';
import 'book_pages.dart' show booksMenu;
import 'menus.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';
import 'transfer_pages.dart' show transferMenu;
import 'widgets/fit_box.dart';
import 'widgets/format.dart';

// ------------------------------------------------- source and destination
/// Where the file is, who serves it, and which device makes the sound.
({String stored, String plays}) routeOf(AppServices s, Track t) {
  final ds = s.maybe<DeviceApi>();
  final src = ds?.sourceLabel(t) ?? (isLocalPath(t.uri) ? 'This device' : 'Network');
  return (stored: src, plays: 'This device');
}

// ------------------------------------------------------------ compact player
/// An original compact player: artwork, title, progress, big touch buttons
/// and where it plays. Works without wheel gestures; the wheel still
/// changes volume.
class CompactPlayerPage extends WheelPage with IdleExempt {
  @override
  String get title => 'Mini Player';

  @override
  void onRotate(int steps) => services.playback.setVolume(services.playback.volume + steps * 2);
  @override
  void onCenter() => services.playback.playPause();

  @override
  Widget build(BuildContext context) => const _CompactView();
}

class _CompactView extends StatelessWidget {
  const _CompactView();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final pb = s.playback;
    final cur = pb.current;
    if (cur == null) return Center(child: Text('Nothing playing', style: TextStyle(color: t.screenText)));
    final route = routeOf(s, cur);
    return LayoutBuilder(builder: (context, box) {
      final art = math.min(box.maxWidth * 0.42, box.maxHeight * 0.4);
      // The tooltip is also the screen-reader label (announced once).
      Widget btn(IconData i, String label, VoidCallback f, {double scale = 1}) =>
          IconButton(onPressed: f, tooltip: label, iconSize: 34 * scale, color: t.screenText, icon: Icon(i));
      return Padding(
        padding: const EdgeInsets.all(10),
        child: FitBox(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox.square(dimension: art, child: _Art(track: cur)),
            const SizedBox(height: 8),
            Text(cur.title, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.screenText, fontSize: 18, fontWeight: FontWeight.w700)),
            if (!cur.isVideo) Text(cur.displayArtist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.screenText.withValues(alpha: 0.75))),
            ValueListenableBuilder<Duration>(
              valueListenable: pb.position,
              builder: (context, pos, _) => Column(children: [
                Semantics(
                  label: 'Position ${formatDuration(pos)} of ${formatDuration(pb.duration)}',
                  child: ExcludeSemantics(
                    child: Slider(
                      value: pb.duration.inMilliseconds == 0 ? 0 : (pos.inMilliseconds / pb.duration.inMilliseconds).clamp(0.0, 1.0),
                      activeColor: t.highlight,
                      onChanged: (v) => pb.seek(pb.duration * v),
                    ),
                  ),
                ),
                Text('${formatDuration(pos)} / ${formatDuration(pb.duration)}', style: TextStyle(color: t.screenText.withValues(alpha: 0.7), fontSize: 12)),
              ]),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              btn(Icons.skip_previous_rounded, 'Previous', pb.previous),
              btn(pb.playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, pb.playing ? 'Pause' : 'Play', pb.playPause, scale: 1.6),
              btn(Icons.skip_next_rounded, 'Next', pb.next),
            ]),
            Text('Plays on: ${route.plays} · From: ${route.stored}', textAlign: TextAlign.center, style: TextStyle(color: t.accent, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
    });
  }
}

class _Art extends StatelessWidget {
  const _Art({required this.track});
  final Track track;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    return FutureBuilder<Uint8List?>(
      key: ValueKey(track.uri),
      future: s.library.artworkFor(track),
      builder: (context, snap) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: snap.data != null
            ? Image.memory(snap.data!, fit: BoxFit.cover, semanticLabel: 'Artwork')
            : Container(color: t.highlight, child: Icon(track.isVideo ? Icons.movie_rounded : Icons.music_note_rounded, color: Colors.white, size: 48)),
      ),
    );
  }
}

// ---------------------------------------------------------- display modes
MenuPage displayModesMenu() => MenuPage('Display & Screen-Off', (s) {
      final st = s.settings;
      final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      return [
        MenuEntry('A. Background Audio', chevron: true, onSelect: () => s.nav.push(TextPage('Background Audio', [
              'Music keeps playing with the screen off or while you use other apps. Lock-screen, notification and headset controls work through the system media controls.',
              if (android) 'Android shows a playback notification while music plays; this is what allows it to continue in the background.',
              'Some phones stop background apps to save battery. If music stops when the screen is off, allow RetroWheel to run in the background in your phone\'s battery settings.',
            ]))),
        MenuEntry('B. Dim Music Screen', chevron: true, onSelect: () => s.nav.push(DimPlayerPage())),
        MenuEntry('C. System Always-On Display', chevron: true, onSelect: () => s.nav.push(TextPage('Always-On Display', const [
              'Some phones and tablets show the playing song on their own always-on display. RetroWheel supports this only through the standard media controls; it does not draw its own always-on screen.',
              'What appears (if anything), animations and touch controls depend on the manufacturer and model. The wheel is not available there.',
              'If your device has no such feature, use Background Audio, or the Dim Music Screen while charging.',
            ]))),
        MenuEntry('Mini Player', chevron: true, onSelect: () => s.nav.push(CompactPlayerPage())),
        MenuEntry('Hide Song Titles on Lock Screen & Widget', detail: st.hideTitles ? 'On' : 'Off', onSelect: () {
          st.setHideTitles(!st.hideTitles);
          SystemMedia.hideTitles = st.hideTitles;
        }),
        if (android) const MenuEntry('Home-screen widget: long-press your home screen › Widgets › RetroWheel. It shows the song, where it plays, and play/skip buttons.'),
      ];
    });

/// B. Dim Music Screen: a foreground, low-brightness player. Elements move
/// slightly every minute to limit burn-in. It keeps the screen on while
/// open, which uses more power than Background Audio.
class DimPlayerPage extends WheelPage with FullWindowPage, IdleExempt {
  @override
  String get title => 'Dim Music Screen';
  bool _dimmed = false;

  @override
  void onCenter() => services.playback.playPause();
  @override
  void onRotate(int steps) => services.playback.setVolume(services.playback.volume + steps * 2);
  @override
  void onLeave() => setWindowDim(false);

  @override
  Widget build(BuildContext context) {
    if (!_dimmed) {
      _dimmed = true;
      setWindowDim(true);
    }
    return const _DimView();
  }
}

class _DimView extends StatefulWidget {
  const _DimView();
  @override
  State<_DimView> createState() => _DimViewState();
}

class _DimViewState extends State<_DimView> {
  Timer? _t;
  int _step = 0;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(minutes: 1), (_) => setState(() => _step++));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final pb = s.playback;
    final cur = pb.current;
    final still = s.settings.reduceMotion || MediaQuery.disableAnimationsOf(context);
    final align = still ? Alignment.center : Alignment(math.sin(_step * 1.7) * 0.6, math.cos(_step * 1.3) * 0.6);
    const fg = Color(0xFF6E6E6E);
    return Container(
      color: Colors.black,
      child: Stack(children: [
        Align(
          alignment: align,
          child: Semantics(
            liveRegion: true,
            label: cur == null ? 'Nothing playing' : '${cur.title}${pb.playing ? ', playing' : ', paused'}',
            child: ExcludeSemantics(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(cur?.title ?? 'Nothing playing', style: const TextStyle(color: fg, fontSize: 22)),
                if (cur != null && !cur.isVideo) Text(cur.displayArtist, style: const TextStyle(color: Color(0xFF4A4A4A), fontSize: 15)),
                const SizedBox(height: 8),
                Icon(pb.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: fg, size: 28),
              ]),
            ),
          ),
        ),
        const Positioned(
          left: 12, right: 12, bottom: 8,
          child: Text('Dim screen: uses more battery than turning the screen off. Center plays/pauses · MENU exits.',
              textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF3A3A3A), fontSize: 11)),
        ),
      ]),
    );
  }
}

// --------------------------------------------------------------- simple mode
/// Large, simple main menu for an old phone used as a music player.
List<MenuEntry> simpleRootEntries(AppServices s) => [
      if (s.playback.hasMedia) MenuEntry('Now Playing', chevron: true, onSelect: () => s.nav.push(CompactPlayerPage())),
      MenuEntry('Songs', chevron: true, onSelect: () => s.nav.push(trackList('Songs', (s) => s.library.songs, empty: 'No music yet — use Transfer Music'))),
      MenuEntry('Albums', chevron: true, onSelect: () => s.nav.push(groupMenu('Albums', (s) => s.library.albums))),
      MenuEntry('Audiobooks', chevron: true, onSelect: () => s.nav.push(booksMenu(ContentType.audiobook))),
      MenuEntry('Shuffle All', onSelect: () {
        if (s.library.songs.isEmpty) return s.nav.toast('No songs yet');
        playFrom(s, s.library.songs, 0, shuffle: true);
      }),
      MenuEntry('Transfer Music', chevron: true, onSelect: () => s.nav.push(transferMenu())),
      MenuEntry('Battery & Music Sources', chevron: true, onSelect: () => s.nav.push(_statusPage())),
      MenuEntry('Exit Simple Mode', chevron: true, onSelect: () => s.nav.push(MenuPage('Exit Simple Mode?', (s) => [
            MenuEntry('Stay in Simple Mode', onSelect: s.nav.back),
            MenuEntry('Exit to the Full Menu', onSelect: () {
              s.settings.setSimpleMode(false);
              s.nav.popToRoot();
            }),
          ]))),
    ];

MenuPage _statusPage() {
  String battery = 'checking…';
  var asked = false;
  return MenuPage('Battery & Sources', (s) {
    if (!asked) {
      asked = true;
      batteryStatus().then((b) {
        battery = b?.percent == null ? 'not reported on this device' : '${b!.percent}%${b.charging ? ', charging' : ''}';
        s.nav.refresh();
      });
    }
    final local = s.library.all.where((t) => isLocalPath(t.uri)).length;
    final remote = s.library.all.length - local;
    final ds = s.maybe<DeviceApi>();
    return [
      MenuEntry('Battery', detail: battery),
      MenuEntry('On this device', detail: '$local files (play offline)'),
      if (remote > 0) MenuEntry('From your hub or server', detail: '$remote files (need the network)'),
      if (ds != null) for (final r in ds.rows.where((r) => r.type == 'hub')) MenuEntry(r.name, detail: r.online ? 'online' : 'offline'),
      const MenuEntry('Simple Mode keeps animations off and text large. Open RetroWheel yourself; it cannot start automatically or lock the phone to this app.'),
    ];
  });
}
