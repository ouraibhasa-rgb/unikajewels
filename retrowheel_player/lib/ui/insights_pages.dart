import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../insights/insights_service.dart';
import '../insights/recommender.dart';
import '../insights/schedule.dart';
import '../library/track.dart';
import '../nav/nav.dart';
import 'menus.dart';
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

InsightsService _ins(AppServices s) => s.get<InsightsService>();

String _ago(int? utc) {
  if (utc == null) return 'never';
  final d = DateTime.now().toUtc().difference(DateTime.fromMillisecondsSinceEpoch(utc, isUtc: true));
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inDays < 1) return '${d.inHours} h ago';
  return '${d.inDays} d ago';
}

String _when(int? utc) {
  if (utc == null) return '—';
  final l = DateTime.fromMillisecondsSinceEpoch(utc, isUtc: true).toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

List<Track> _tracksOf(AppServices s, List<String> ids) => [for (final id in ids) s.library.byStableId(id)].whereType<Track>().toList();

// ================================================================== mixes

MenuPage mixesMenu() => MenuPage('Mixes', (s) {
      final ins = _ins(s);
      return [
        for (final k in MixKind.values)
          MenuEntry(k.title,
              chevron: true,
              detail: ins.mixes[k].current == null ? 'not made yet' : _ago(ins.mixes[k].lastRefreshedUtc),
              onSelect: () => s.nav.push(mixPage(k))),
        MenuEntry('Mix Preferences', icon: Icons.tune_rounded, chevron: true, onSelect: () => s.nav.push(mixPrefsMenu())),
      ];
    });

MenuPage mixPage(MixKind k) => MenuPage(k.title, (s) {
      final ins = _ins(s);
      final st = ins.mixes[k];
      final v = st.current;
      final tracks = v == null ? <Track>[] : _tracksOf(s, v.trackIds);
      return [
        if (k == MixKind.mood)
          MenuEntry('Mood or Activity', detail: ins.mixes.mood ?? 'choose', chevron: true, onSelect: () => s.nav.push(MenuPage('Mood or Activity', (s) => [
                for (final m in InsightsService.moods)
                  MenuEntry(m, checked: ins.mixes.mood == m, onSelect: () {
                    ins.mixes.mood = m;
                    ins.mixes.save();
                    ins.refresh(MixKind.mood);
                    s.nav.back();
                  }),
              ]))),
        if (tracks.isNotEmpty) MenuEntry('Play', icon: Icons.play_arrow_rounded, onSelect: () => playFrom(s, tracks, 0)),
        if (tracks.isNotEmpty) MenuEntry('Shuffle', icon: Icons.shuffle_rounded, onSelect: () => playFrom(s, tracks, 0, shuffle: true)),
        MenuEntry(v == null ? 'Make This Mix' : 'Refresh Now', icon: Icons.refresh_rounded, onSelect: () {
          // Never touches the current queue: the new version is used the
          // next time this mix is played.
          ins.refresh(k);
          s.nav.toast(s.playback.hasMedia ? 'Refreshed — your current queue is unchanged' : 'Refreshed');
        }),
        if (st.pending != null)
          MenuEntry('Use New Version', icon: Icons.new_releases_outlined, detail: '${st.pending!.trackIds.length} songs', onSelect: () {
            ins.mixes.applyPending(k);
            s.nav.toast('Updated');
          }),
        if (st.previous != null)
          MenuEntry('Restore Previous Version', icon: Icons.undo_rounded, onSelect: () {
            ins.mixes.undo(k);
            s.nav.toast('Restored');
          }),
        if (tracks.isNotEmpty)
          MenuEntry('Save as Playlist', icon: Icons.playlist_add_check_rounded, onSelect: () {
            final d = DateTime.now();
            s.playlists.create('${k.title} ${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
                description: 'Saved from ${k.title}', tracks: tracks);
            s.nav.toast('Saved as a playlist (it will not change)');
          }),
        if (v != null)
          MenuEntry('Why These Songs?', chevron: true, onSelect: () => s.nav.push(TextPage('Why These Songs', [
                if (v.note != null) v.note!,
                for (final t in tracks) '${t.title} — ${v.reasons[t.stableId] ?? ''}',
              ]))),
        MenuEntry('Refresh Schedule', detail: st.schedule.label, chevron: true, onSelect: () => s.nav.push(scheduleMenu(k))),
        MenuEntry('Update Contents Automatically', detail: st.autoApply ? 'On' : 'Off', onSelect: () {
          st.autoApply = !st.autoApply;
          ins.mixes.save();
        }),
        MenuEntry('Compute in Background', detail: st.backgroundCompute ? 'On' : 'Off', onSelect: () {
          st.backgroundCompute = !st.backgroundCompute;
          ins.mixes.save();
        }),
        MenuEntry('Last Refreshed', detail: _when(st.lastRefreshedUtc)),
        MenuEntry('Next Refresh', detail: st.schedule.kind == 'manual' ? 'manual' : _when(st.nextRunUtc), chevron: true,
            onSelect: () => s.nav.push(TextPage('About Scheduling', [
                  'Next scheduled refresh: ${_when(st.nextRunUtc)} (your local time).',
                  'Refreshes run while RetroWheel is open. Phones may suspend apps in the background, so if the app is closed at that time the mix refreshes the next time you open it. Exact-time background refresh is not guaranteed on any platform.',
                  'A refresh never changes the song that is playing or your Up Next queue.',
                ]))),
        if (v?.note != null) MenuEntry(v!.note!),
        for (var i = 0; i < tracks.length; i++)
          MenuEntry(tracks[i].title, detail: tracks[i].displayArtist, onSelect: () => playFrom(s, tracks, i)),
      ];
    });

MenuPage scheduleMenu(MixKind k) => MenuPage('Refresh Schedule', (s) {
      final ins = _ins(s);
      final cur = ins.mixes[k].schedule;
      void set(RefreshSchedule r) {
        ins.mixes.setSchedule(k, r, DateTime.now().toUtc());
        s.nav.back();
      }

      return [
        MenuEntry('Manual Only', checked: cur.kind == 'manual', onSelect: () => set(const RefreshSchedule.manual())),
        for (final h in const [6, 7, 8, 18, 21])
          MenuEntry('Daily at ${h.toString().padLeft(2, '0')}:00', checked: cur.kind == 'daily' && cur.hour == h, onSelect: () => set(RefreshSchedule.daily(hour: h))),
        MenuEntry('Weekly (Monday 07:00)', checked: cur.kind == 'weekly', onSelect: () => set(const RefreshSchedule.weekly(weekday: 1, hour: 7))),
        for (final i in const [6, 12, 48])
          MenuEntry('Every $i hours', checked: cur.kind == 'interval' && cur.intervalHours == i, onSelect: () => set(RefreshSchedule.interval(i))),
        MenuEntry('Custom Daily Time…', chevron: true, onSelect: () => s.nav.push(_hourPicker(k, (h) => _minutePicker(k, (m) => RefreshSchedule.daily(hour: h, minute: m))))),
        MenuEntry('Custom Weekly…', chevron: true, onSelect: () => s.nav.push(_dayPicker(k))),
        MenuEntry('Custom Interval…', chevron: true, onSelect: () => s.nav.push(MenuPage('Every…', (s) => [
              for (final i in const [1, 2, 3, 4, 8, 24, 72, 168, 336])
                MenuEntry(i < 24 ? 'Every $i hour${i == 1 ? '' : 's'}' : 'Every ${i ~/ 24} days', onSelect: () => _setAndClose(s, k, RefreshSchedule.interval(i), 2)),
            ]))),
        MenuEntry('Current: ${cur.label}'),
      ];
    });

const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

void _setAndClose(AppServices s, MixKind k, RefreshSchedule r, int depth) {
  _ins(s).mixes.setSchedule(k, r, DateTime.now().toUtc());
  for (var i = 0; i < depth; i++) {
    s.nav.back();
  }
  s.nav.toast('Refresh: ${r.label} (local time)');
}

MenuPage _dayPicker(MixKind k) => MenuPage('Day', (s) => [
      for (var d = 1; d <= 7; d++)
        MenuEntry(_days[d - 1], chevron: true, onSelect: () => s.nav.push(_hourPicker(k, (h) => _minutePicker(k, (m) => RefreshSchedule.weekly(weekday: d, hour: h, minute: m), depth: 4)))),
    ]);

MenuPage _hourPicker(MixKind k, MenuPage Function(int hour) next) => MenuPage('Hour', (s) => [
      for (var h = 0; h < 24; h++) MenuEntry('${h.toString().padLeft(2, '0')}:__', chevron: true, onSelect: () => s.nav.push(next(h))),
    ]);

MenuPage _minutePicker(MixKind k, RefreshSchedule Function(int minute) make, {int depth = 3}) => MenuPage('Minute', (s) => [
      for (var m = 0; m < 60; m += 5) MenuEntry(':${m.toString().padLeft(2, '0')}', onSelect: () => _setAndClose(s, k, make(m), depth)),
    ]);

MenuPage mixPrefsMenu() => MenuPage('Mix Preferences', (s) {
      final m = _ins(s).mixes;
      return [
        MenuEntry('Personalization', detail: m.paused ? 'Paused' : 'On', onSelect: () {
          m.paused = !m.paused;
          m.save();
        }),
        MenuEntry('Familiar ↔ Discovery', detail: '${(m.familiarity * 100).round()}% familiar', onSelect: () {
          const steps = [0.3, 0.5, 0.7, 0.9];
          final i = steps.indexWhere((x) => (x - m.familiarity).abs() < 0.05);
          m.familiarity = steps[(i + 1) % steps.length];
          m.save();
        }),
        MenuEntry('Freshness (avoid repeats)', detail: m.freshness < 0.25 ? 'Low' : m.freshness < 0.75 ? 'Medium' : 'High', onSelect: () {
          m.freshness = m.freshness < 0.25 ? 0.5 : m.freshness < 0.75 ? 1.0 : 0.0;
          m.save();
        }),
        MenuEntry('Songs per Artist (max)', detail: '${m.maxPerArtist}', onSelect: () {
          m.maxPerArtist = m.maxPerArtist >= 5 ? 1 : m.maxPerArtist + 1;
          m.save();
        }),
        MenuEntry('Excluded Songs', detail: '${m.excludeTracks.length}', chevron: true, onSelect: () => s.nav.push(MenuPage('Excluded Songs', (s) => [
              for (final id in m.excludeTracks.toList())
                MenuEntry(s.library.byStableId(id)?.title ?? id, detail: 'include again', onSelect: () {
                  m.excludeTracks.remove(id);
                  m.save();
                }),
            ], emptyHint: 'Long-press a song → Don\'t Recommend'))),
        MenuEntry('Excluded Artists', detail: '${m.excludeArtists.length}', chevron: true, onSelect: () => s.nav.push(MenuPage('Excluded Artists', (s) => [
              for (final a in s.library.artists.keys)
                MenuEntry(a, checked: m.excludeArtists.contains(a.toLowerCase()), onSelect: () {
                  final k = a.toLowerCase();
                  m.excludeArtists.contains(k) ? m.excludeArtists.remove(k) : m.excludeArtists.add(k);
                  m.save();
                }),
            ]))),
        MenuEntry('Excluded Playlists', detail: '${m.excludePlaylists.length}', chevron: true, onSelect: () => s.nav.push(MenuPage('Excluded Playlists', (s) => [
              for (final p in s.playlists.playlists)
                MenuEntry(p.name, checked: m.excludePlaylists.contains(p.id), onSelect: () {
                  m.excludePlaylists.contains(p.id) ? m.excludePlaylists.remove(p.id) : m.excludePlaylists.add(p.id);
                  m.save();
                }),
            ]))),
      ];
    });

// ======================================================== feedback/mood

List<MenuEntry> feedbackEntries(AppServices s, Track t) {
  final ins = _ins(s);
  final st = ins.profile.tracks[t.stableId];
  return [
    MenuEntry(st?.disliked == true ? 'Undo Dislike' : 'Dislike (never in mixes)', icon: Icons.thumb_down_alt_outlined, onSelect: () {
      ins.feedback(t.stableId, st?.disliked == true ? 'undislike' : 'dislike');
      s.nav.refresh();
    }),
    MenuEntry(st?.less == true ? 'Undo Play Less' : 'Play Less Often', icon: Icons.trending_down_rounded, onSelect: () {
      ins.feedback(t.stableId, st?.less == true ? 'unless' : 'less');
      s.nav.refresh();
    }),
    MenuEntry(ins.mixes.excludeTracks.contains(t.stableId) ? 'Allow in Mixes' : 'Don\'t Recommend', icon: Icons.block_rounded, onSelect: () {
      final m = ins.mixes;
      m.excludeTracks.contains(t.stableId) ? m.excludeTracks.remove(t.stableId) : m.excludeTracks.add(t.stableId);
      m.save();
    }),
  ];
}

MenuPage moodMenu() => MenuPage('Mood or Activity', (s) {
      final ins = _ins(s);
      return [
        MenuEntry('None', checked: ins.currentMood == null, onSelect: () {
          ins.currentMood = null;
          s.nav.back();
        }),
        for (final m in InsightsService.moods)
          MenuEntry(m, checked: ins.currentMood == m, onSelect: () {
            ins.currentMood = m;
            s.nav.back();
            s.nav.toast('Listening tagged "$m" until you change it');
          }),
      ];
    });

// =============================================== profile & privacy

MenuPage listeningMenu() => MenuPage('Listening & Privacy', (s) {
      final ins = _ins(s);
      final prefs = s.settings.prefs;
      final retention = ins.history.retentionDays;
      return [
        MenuEntry('Your Listening Profile', chevron: true, onSelect: () => s.nav.push(profilePage())),
        MenuEntry('Listener', detail: currentListener(prefs), chevron: true, onSelect: () => s.nav.push(listenerMenu())),
        MenuEntry('Private Session', detail: s.settings.privateSession ? 'On — not recording' : 'Off', onSelect: () => s.settings.setPrivateSession(!s.settings.privateSession)),
        MenuEntry('Mood or Activity', detail: ins.currentMood ?? 'none', chevron: true, onSelect: () => s.nav.push(moodMenu())),
        MenuEntry('Keep History', detail: retention == 0 ? 'Forever' : '$retention days', onSelect: () {
          const steps = [0, 30, 90, 365];
          ins.history.setRetentionDays(steps[(steps.indexOf(retention) + 1) % steps.length]);
          s.nav.refresh();
        }),
        MenuEntry('History Stored', detail: '${ins.history.sessions.length} listens · on this device only'),
        MenuEntry('Export History', onSelect: () => s.run(() async {
              final saved = await FilePicker.saveFile(
                  dialogTitle: 'Export listening history',
                  fileName: 'retrowheel-history.json',
                  bytes: Uint8List.fromList(utf8.encode(ins.history.export())),
                  mimeType: 'application/json');
              return saved == null ? 'Export cancelled' : 'Exported';
            })),
        MenuEntry('Delete All History…', chevron: true, onSelect: () => s.nav.push(MenuPage('Delete all history?', (s) => [
              MenuEntry('Cancel', onSelect: s.nav.back),
              MenuEntry('Delete History, Profile and Mixes', onSelect: () {
                ins.history.deleteAll();
                s.nav.back();
                s.nav.toast('History deleted');
              }),
            ]))),
        const MenuEntry('Sync History to Other Devices', detail: 'Off (opt-in in My Devices)'),
      ];
    });

TextPage profilePage() => _ProfilePage();

class _ProfilePage extends TextPage {
  _ProfilePage() : super('Listening Profile', const []);

  @override
  List<String> get lines {
    final ins = services.get<InsightsService>();
    final likedArtists = <String, int>{};
    for (final e in ins.profile.tracks.entries) {
      final t = services.library.byStableId(e.key);
      if (t != null && e.value.plays > 0) likedArtists[t.displayArtist] = (likedArtists[t.displayArtist] ?? 0) + e.value.plays;
    }
    final top = likedArtists.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [
      ...ins.observations(),
      if (top.isNotEmpty) 'Artists you play most: ${top.take(5).map((e) => '${e.key} (${e.value})').join(', ')}.',
      'Mix balance: ${(ins.mixes.familiarity * 100).round()}% familiar. Change it in Music › Mixes › Mix Preferences.',
      'To correct this profile, use Dislike, Play Less or Don\'t Recommend on any song (long-press center), or delete history in Listening & Privacy.',
    ];
  }
}

MenuPage listenerMenu() => MenuPage('Who\'s Listening', (s) {
      final prefs = s.settings.prefs;
      final cur = currentListener(prefs);
      return [
        for (final n in listeners(prefs))
          MenuEntry(n, checked: n == cur, onSelect: () {
            switchListener(s, prefs, n);
            s.nav.toast('Listening as $n');
          }),
        MenuEntry('Add Listener…', icon: Icons.person_add_alt_rounded, chevron: true, onSelect: () => s.nav.push(_AddListenerPage())),
      ];
    });

class _AddListenerPage extends MenuPage {
  _AddListenerPage() : super('Add Listener', (s) => const []);
  String name = '';

  @override
  List<MenuEntry> get entries => [
        MenuEntry('Add and Switch', icon: Icons.check_rounded, onSelect: () {
          final n = name.trim();
          if (n.isEmpty) return;
          switchListener(services, services.settings.prefs, n);
          nav.back();
          nav.toast('Listening as $n');
        }),
        MenuEntry('Cancel', onSelect: nav.back),
      ];

  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(label: 'Name', hint: 'e.g. Sam', autofocus: true, onChanged: (v) => name = v);
}
