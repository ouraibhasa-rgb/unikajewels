import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../library/track.dart';
import '../nav/nav.dart';
import '../theme/wheel_theme.dart';
import 'glass.dart';
import 'backgrounds.dart';
import 'music_pages.dart';
import 'widgets/format.dart';

/// Optional iPad/desktop panel next to the compact Classic device:
/// library, playlists (drag to reorder) and an editable Up Next queue.
/// Everything routes through the same services as the wheel UI.
class ExpandedPanel extends StatefulWidget {
  const ExpandedPanel({super.key, required this.glass});
  final GlassSpec glass;

  @override
  State<ExpandedPanel> createState() => _ExpandedPanelState();
}

class _ExpandedPanelState extends State<ExpandedPanel> {
  int tab = 0; // 0 library, 1 playlists, 2 up next
  String query = '';
  String? openPlaylist;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final text = TextStyle(color: t.screenText, fontSize: 14);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 16, 16),
      child: GlassSurface(
        spec: widget.glass,
        color: t.screen,
        radius: BorderRadius.circular(18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: ZoneBackground(zone: BgZone.panel, scrimColor: t.screen, child: Material(
          type: MaterialType.transparency,
          child: Column(children: [
            _NowPlayingStrip(theme: t),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Library'), icon: Icon(Icons.library_music_outlined)),
                  ButtonSegment(value: 1, label: Text('Playlists'), icon: Icon(Icons.queue_music_rounded)),
                  ButtonSegment(value: 2, label: Text('Up Next'), icon: Icon(Icons.playlist_play_rounded)),
                ],
                selected: {tab},
                onSelectionChanged: (v) => setState(() {
                  tab = v.first;
                  openPlaylist = null;
                }),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([s.library, s.playback, s.playlists]),
                builder: (context, _) => switch (tab) {
                  0 => _library(s, t, text),
                  1 => openPlaylist == null ? _playlists(s, t, text) : _playlistEditor(s, t, text, openPlaylist!),
                  _ => _queue(s, t, text),
                },
              ),
            ),
          ]),
        ))),
      ),
    );
  }

  Widget _library(AppServices s, WheelTheme t, TextStyle text) {
    final list = query.trim().isEmpty ? s.library.songs : s.library.search(query, includeVideos: false);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: TextField(
          decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search_rounded), hintText: 'Search library', border: OutlineInputBorder()),
          style: text,
          onChanged: (v) => setState(() => query = v),
        ),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: list.length,
          itemBuilder: (c, i) => ListTile(
            dense: true,
            title: Text(list[i].title, style: text, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${list[i].displayArtist} · ${list[i].displayAlbum}', style: text.copyWith(fontSize: 12, color: t.screenText.withValues(alpha: 0.7)), maxLines: 1),
            onTap: () => s.playback.playQueue(list, i),
            trailing: PopupMenuButton<String>(
              tooltip: 'Song options',
              onSelected: (v) {
                if (v == 'next') s.playback.playNext([list[i]]);
                if (v == 'end') s.playback.addToQueue([list[i]]);
                if (v == 'pl') s.nav.push(addToPlaylistMenu([list[i]]));
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'next', child: Text('Play Next')),
                PopupMenuItem(value: 'end', child: Text('Add to Up Next')),
                PopupMenuItem(value: 'pl', child: Text('Add to Playlist…')),
              ],
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _playlists(AppServices s, WheelTheme t, TextStyle text) => ListView(children: [
        ListTile(
          leading: const Icon(Icons.add_rounded),
          title: Text('Create Playlist', style: text.copyWith(fontWeight: FontWeight.w700)),
          onTap: () => s.nav.push(CreatePlaylistPage()),
        ),
        for (final p in s.playlists.playlists)
          ListTile(
            title: Text(p.name, style: text),
            subtitle: Text('${p.trackIds.length} songs', style: text.copyWith(fontSize: 12)),
            onTap: () => setState(() => openPlaylist = p.id),
            trailing: IconButton(tooltip: 'Play', icon: const Icon(Icons.play_arrow_rounded), onPressed: () => s.playback.playQueue(s.playlists.resolve(p.id).playable, 0)),
          ),
      ]);

  Widget _playlistEditor(AppServices s, WheelTheme t, TextStyle text, String id) {
    final p = s.playlists.byId(id);
    if (p == null) return const SizedBox();
    final ids = p.trackIds;
    return Column(children: [
      ListTile(
        leading: IconButton(tooltip: 'Back to playlists', icon: const Icon(Icons.arrow_back_rounded), onPressed: () => setState(() => openPlaylist = null)),
        title: Text(p.name, style: text.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text('Drag to reorder · removing a song keeps the file', style: text.copyWith(fontSize: 12)),
      ),
      Expanded(
        child: ReorderableListView.builder(
          itemCount: ids.length,
          onReorderItem: (from, to) => s.playlists.move(id, from, to),
          itemBuilder: (c, i) {
            final tr = s.library.byStableId(ids[i]);
            return _row(
              key: ValueKey(p.ordered[i].entryId),
              text: text,
              title: tr?.title ?? 'Not on this device',
              subtitle: tr?.displayArtist ?? '',
              onUp: i > 0 ? () => s.playlists.move(id, i, i - 1) : null,
              onDown: i < ids.length - 1 ? () => s.playlists.move(id, i, i + 1) : null,
              onRemove: () => s.playlists.removeAt(id, i),
            );
          },
        ),
      ),
    ]);
  }

  Widget _queue(AppServices s, WheelTheme t, TextStyle text) {
    final q = s.playback.queue;
    if (q.isEmpty) return Center(child: Text('Nothing queued', style: text));
    return ReorderableListView.builder(
      itemCount: q.length,
      onReorderItem: (from, to) => s.playback.moveInQueue(from, to),
      itemBuilder: (c, i) => _row(
        key: ValueKey('${q[i].uri}#$i'),
        text: text,
        title: q[i].title,
        subtitle: i == s.playback.index ? 'Playing' : q[i].displayArtist,
        bold: i == s.playback.index,
        onTap: () => s.playback.jumpTo(i),
        onUp: i > 0 ? () => s.playback.moveInQueue(i, i - 1) : null,
        onDown: i < q.length - 1 ? () => s.playback.moveInQueue(i, i + 1) : null,
        onRemove: i == s.playback.index ? null : () => s.playback.removeFromQueue(i),
      ),
    );
  }

  /// Row with drag handle plus explicit, screen-reader friendly controls.
  Widget _row({required Key key, required TextStyle text, required String title, required String subtitle, bool bold = false, VoidCallback? onTap, VoidCallback? onUp, VoidCallback? onDown, VoidCallback? onRemove}) =>
      Semantics(
        key: key,
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Move up'): ?onUp,
          const CustomSemanticsAction(label: 'Move down'): ?onDown,
          const CustomSemanticsAction(label: 'Remove'): ?onRemove,
        },
        child: ListTile(
          dense: true,
          onTap: onTap,
          title: Text(title, style: text.copyWith(fontWeight: bold ? FontWeight.w800 : FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(subtitle, style: text.copyWith(fontSize: 12), maxLines: 1),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(tooltip: 'Move up', icon: const Icon(Icons.arrow_upward_rounded, size: 18), onPressed: onUp),
            IconButton(tooltip: 'Move down', icon: const Icon(Icons.arrow_downward_rounded, size: 18), onPressed: onDown),
            IconButton(tooltip: 'Remove', icon: const Icon(Icons.close_rounded, size: 18), onPressed: onRemove),
          ]),
        ),
      );
}

class _NowPlayingStrip extends StatelessWidget {
  const _NowPlayingStrip({required this.theme});
  final WheelTheme theme;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = theme;
    final cur = s.playback.current;
    return ListenableBuilder(
      listenable: s.playback,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Icon(Icons.graphic_eq_rounded, color: t.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(cur == null ? 'Nothing playing' : '${cur.title} — ${cur.displayArtist}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.screenText, fontWeight: FontWeight.w700)),
          ),
          if (cur != null)
            ValueListenableBuilder<Duration>(
              valueListenable: s.playback.position,
              builder: (c, pos, _) => Text('${formatDuration(pos)} / ${formatDuration(s.playback.duration)}', style: TextStyle(color: t.screenText.withValues(alpha: 0.7))),
            ),
          IconButton(tooltip: 'Previous', onPressed: s.playback.previous, icon: Icon(Icons.skip_previous_rounded, color: t.screenText)),
          IconButton(tooltip: s.playback.playing ? 'Pause' : 'Play', onPressed: s.playback.playPause, icon: Icon(s.playback.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: t.screenText)),
          IconButton(tooltip: 'Next', onPressed: s.playback.next, icon: Icon(Icons.skip_next_rounded, color: t.screenText)),
        ]),
      ),
    );
  }
}

/// Background for the Glass appearance: theme gradient plus the current
/// album artwork, softly blurred, so the art stays visible behind glass.
class GlassBackdrop extends StatefulWidget {
  const GlassBackdrop({super.key, required this.theme});
  final WheelTheme theme;

  @override
  State<GlassBackdrop> createState() => _GlassBackdropState();
}

class _GlassBackdropState extends State<GlassBackdrop> {
  Uint8List? _art;
  String? _for;

  Future<void> _load(AppServices s, Track? t) async {
    if (t?.uri == _for) return;
    _for = t?.uri;
    final bytes = t == null ? null : await s.library.artworkFor(t);
    if (mounted && _for == t?.uri) setState(() => _art = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = widget.theme;
    _load(s, s.playback.current);
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(t.backdrop, t.accent, 0.35)!, t.backdrop, Color.lerp(t.backdrop, t.body, 0.4)!],
          ),
        ),
      ),
      if (_art != null)
        Opacity(
          opacity: 0.55,
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Image.memory(_art!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox()),
          ),
        ),
      // Soft light blobs give the glass something to refract.
      Positioned(left: -60, top: -40, child: _blob(t.accent.withValues(alpha: 0.35), 260)),
      Positioned(right: -80, bottom: -60, child: _blob(t.highlight.withValues(alpha: 0.28), 320)),
    ]);
  }

  Widget _blob(Color c, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)])),
      );
}
