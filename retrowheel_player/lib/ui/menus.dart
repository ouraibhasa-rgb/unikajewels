import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/capabilities.dart';
import '../core/settings.dart';
import '../library/lyrics_service.dart';
import '../library/track.dart';
import '../nav/nav.dart';
import '../theme/wheel_theme.dart';
import 'pages/color_edit_page.dart';
import 'pages/menu_page.dart';
import 'pages/now_playing_page.dart';
import 'pages/text_page.dart';
import 'music_pages.dart';
import 'insights_pages.dart';
import 'brain_pages.dart';
import 'devices_pages.dart';
import 'library_pages.dart';
import 'look_pages.dart';
import 'preset_pages.dart';
import 'transfer_pages.dart';
import 'voice_pages.dart';
import 'personal_pages.dart';
import '../core/personal_text.dart';
import 'book_pages.dart';
import 'player_modes.dart';
import '../library/library_controller.dart' show ContentType;
import '../library/library_health.dart';
import '../core/branding.dart';

const appVersion = '1.1.0';

bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Starts playback of [list] at [i] and opens Now Playing.
void playFrom(AppServices s, List<Track> list, int i, {bool shuffle = false}) {
  if (list.isEmpty) return;
  s.playback.playQueue(list, i, shuffle: shuffle);
  openNowPlaying(s);
}

void openNowPlaying(AppServices s) {
  if (s.nav.top is NowPlayingPage) return;
  s.nav.push(NowPlayingPage());
}

MenuPage rootMenu() => MenuPage(appName, (s) => s.settings.simpleMode ? simpleRootEntries(s) : [
      MenuEntry('Music', chevron: true, onSelect: () => s.nav.push(musicMenu())),
      MenuEntry('Audiobooks', chevron: true, onSelect: () => s.nav.push(booksMenu(ContentType.audiobook))),
      if (s.library.spokenGroups(ContentType.podcast).isNotEmpty)
        MenuEntry('Podcasts', chevron: true, onSelect: () => s.nav.push(booksMenu(ContentType.podcast))),
      MenuEntry('Videos', chevron: true, onSelect: () => s.nav.push(videosMenu())),
      MenuEntry('Shuffle Songs', onSelect: () {
        if (s.library.songs.isEmpty) {
          s.nav.toast('No songs yet — add some in Settings');
        } else {
          playFrom(s, s.library.songs, 0, shuffle: true);
        }
      }),
      if (s.get<CapabilityModel>().has(Feature.transferReceive) || s.get<CapabilityModel>().has(Feature.shareImport))
        MenuEntry('Transfer Music', chevron: true, onSelect: () => s.nav.push(transferMenu())),
      if (s.playback.hasMedia) MenuEntry('Now Playing', chevron: true, onSelect: () => openNowPlaying(s)),
      if (s.playback.hasMedia) MenuEntry('Up Next', chevron: true, detail: '${s.playback.queue.length}', onSelect: () => s.nav.push(queueMenu())),
      if (s.get<CapabilityModel>().has(Feature.musicPresets))
        MenuEntry('Music Presets', chevron: true, onSelect: () => s.nav.push(musicPresetsMenu())),
      MenuEntry('Music Brain', chevron: true, onSelect: () => s.nav.push(BrainChatPage())),
      MenuEntry('Themes', chevron: true, onSelect: () => s.nav.push(themesMenu())),
      MenuEntry('Settings', chevron: true, onSelect: () => s.nav.push(settingsMenu())),
    ]);

MenuPage appearanceMenu() => MenuPage('Appearance', (s) {
      final st = s.settings;
      return [
        for (final a in Appearance.values)
          MenuEntry(switch (a) { Appearance.classic => 'Classic', Appearance.glass => 'Glass', Appearance.system => 'Follow System' },
              checked: st.appearance == a, onSelect: () => st.setAppearance(a)),
        MenuEntry('Album-Colour Accents', detail: st.albumAccent ? 'On' : 'Off', onSelect: () => st.setAlbumAccent(!st.albumAccent)),
        MenuEntry('Reduce Transparency', detail: st.reduceTransparency ? 'On' : 'Off', onSelect: () => st.setReduceTransparency(!st.reduceTransparency)),
        MenuEntry('Low-Power Effects', detail: st.lowPower ? 'On' : 'Off', onSelect: () => st.setLowPower(!st.lowPower)),
        MenuEntry('TV Layout', detail: switch (st.tvMode) { TvMode.auto => st.platformIsTv ? 'Auto (TV detected)' : 'Auto (off)', TvMode.on => 'On', TvMode.off => 'Off' }, onSelect: () {
          st.setTvMode(TvMode.values[(st.tvMode.index + 1) % TvMode.values.length]);
        }),
        MenuEntry('Expanded Layout (iPad & desktop)', detail: st.expandedLayout ? 'On' : 'Off', onSelect: () => st.setExpandedLayout(!st.expandedLayout)),
        const MenuEntry('Glass turns off automatically for high contrast, reduced transparency and low-power mode.'),
      ];
    });

List<MenuEntry> _addMediaEntries(AppServices s, {bool sample = false}) => [
      if (!kIsWeb) MenuEntry('Scan Device', icon: Icons.search_rounded, onSelect: () => s.run(s.library.scanDevice)),
      MenuEntry('Add Files', icon: Icons.add_rounded, onSelect: () => s.run(s.library.addFiles)),
      if (sample && !hasSampleMusic(s)) MenuEntry('Try Sample Music', icon: Icons.music_note_rounded, onSelect: () => s.nav.toast(addSampleMusic(s))),
    ];

MenuPage musicMenu() => MenuPage('Music', (s) {
      final lib = s.library;
      if (lib.songs.isEmpty) return _addMediaEntries(s, sample: true);
      return [
        MenuEntry('Search', chevron: true, icon: Icons.search_rounded, onSelect: () => s.nav.push(SearchPage())),
        MenuEntry('Playlists', chevron: true, detail: '${s.playlists.playlists.length}', onSelect: () => s.nav.push(playlistsMenu())),
        MenuEntry('Mixes', chevron: true, onSelect: () => s.nav.push(mixesMenu())),
        MenuEntry('Songs', chevron: true, detail: '${lib.songs.length}', onSelect: () => s.nav.push(trackList('Songs', (s) => s.library.songs))),
        MenuEntry('Artists', chevron: true, onSelect: () => s.nav.push(groupMenu('Artists', (s) => s.library.artists))),
        MenuEntry('Albums', chevron: true, onSelect: () => s.nav.push(groupMenu('Albums', (s) => s.library.albums))),
        MenuEntry('Genres', chevron: true, onSelect: () => s.nav.push(groupMenu('Genres', (s) => s.library.genres))),
        MenuEntry('Favorites', chevron: true, onSelect: () => s.nav.push(trackList('Favorites', (s) => s.library.favorites,
            empty: 'Long-press the center button on a song for options, including Add to Favorites'))),
        MenuEntry('Recently Added', chevron: true, onSelect: () => s.nav.push(trackList('Recently Added', (s) => s.library.recentlyAdded))),
      ];
    }, emptyHint: 'No music yet');

MenuPage videosMenu() => MenuPage('Videos', (s) {
      final vids = s.library.videos;
      if (vids.isEmpty) return _addMediaEntries(s);
      return [
        for (var i = 0; i < vids.length; i++)
          MenuEntry(vids[i].title, onSelect: () => playFrom(s, s.library.videos, i), onLong: () => s.nav.push(trackOptions(vids[i]))),
      ];
    });

MenuPage trackList(String title, List<Track> Function(AppServices) source, {String empty = 'Nothing here yet'}) =>
    MenuPage(title, (s) {
      final list = source(s);
      final current = s.playback.current;
      return [
        for (var i = 0; i < list.length; i++)
          MenuEntry(
            list[i].title,
            icon: current == list[i] ? Icons.volume_up_rounded : null,
            onSelect: () => playFrom(s, source(s), i),
            onLong: () => s.nav.push(trackOptions(list[i])),
          ),
      ];
    }, emptyHint: empty);

MenuPage groupMenu(String title, Map<String, List<Track>> Function(AppServices) source) => MenuPage(title, (s) {
      final groups = source(s);
      return [
        for (final e in groups.entries)
          MenuEntry(e.key, chevron: true, detail: '${e.value.length}',
              onSelect: () => s.nav.push(trackList(e.key, (s) => source(s)[e.key] ?? const [])),
              onLong: () => s.nav.push(groupOptions(e.key, (s) => source(s)[e.key] ?? const []))),
      ];
    });

MenuPage themesMenu() => MenuPage('Themes', (s) {
      return [
        MenuEntry('Appearance', detail: switch (s.settings.appearance) { Appearance.classic => 'Classic', Appearance.glass => 'Glass', Appearance.system => 'Follow System' }, chevron: true, onSelect: () => s.nav.push(appearanceMenu())),
        MenuEntry('Personal Text', chevron: true, onSelect: () => s.nav.push(personalTextMenu())),
        for (final p in WheelPresets.all)
          MenuEntry(p.name, checked: s.theme.baseTheme.id == p.id, swatch: p.body, onSelect: () => s.theme.apply(p)),
        MenuEntry('Customize Colors', chevron: true, checked: s.theme.baseTheme.id == 'custom', onSelect: () => s.nav.push(customizeMenu())),
        MenuEntry('Backgrounds', chevron: true, onSelect: () => s.nav.push(backgroundsMenu())),
        MenuEntry('Classic Skins (.wsz)', chevron: true, checked: s.theme.baseTheme.id == 'skin', onSelect: () => s.nav.push(skinsMenu())),
        if (s.theme.canUndo) MenuEntry('Undo Last Theme Change', icon: Icons.undo_rounded, onSelect: () {
          s.theme.undo();
          s.nav.toast('Restored ${s.theme.baseTheme.name}');
        }),
      ];
    });

MenuPage customizeMenu() => MenuPage('Customize', (s) {
      final t = s.theme.theme;
      return [
        for (final slot in ThemeSlot.values)
          MenuEntry(slot.label, swatch: t[slot], chevron: true, onSelect: () => s.nav.push(ColorEditPage(slot))),
        MenuEntry('Glossy Finish', detail: t.glossy ? 'On' : 'Off', onSelect: () => s.theme.setGloss(!t.glossy)),
      ];
    });

MenuPage settingsMenu() => MenuPage('Settings', (s) {
      final lib = s.library;
      final th = s.theme;
      return [
        ..._addMediaEntries(s),
        if (s.get<CapabilityModel>().has(Feature.folderPicker))
          MenuEntry('Add Folder', icon: Icons.create_new_folder_outlined, onSelect: () => s.run(lib.addFolder)),
        MenuEntry('Audio', chevron: true, onSelect: () => s.nav.push(audioMenu())),
        MenuEntry('Sleep Timer', chevron: true, onSelect: () => s.nav.push(sleepMenu())),
        MenuEntry('Find Lyrics Online', detail: s.get<LyricsService>().onlineEnabled ? 'On' : 'Off', onSelect: () {
          final ls = s.get<LyricsService>();
          ls.onlineEnabled = !ls.onlineEnabled;
          s.nav.toast(ls.onlineEnabled ? 'On: title, artist, album and length are sent to lrclib.net when you ask' : 'Off');
        }),
        MenuEntry('Appearance', chevron: true, onSelect: () => s.nav.push(appearanceMenu())),
        MenuEntry('Accessibility', chevron: true, onSelect: () => s.nav.push(accessibilityMenu())),
        MenuEntry('Now Playing & Indicator', chevron: true, onSelect: () => s.nav.push(nowPlayingSettingsMenu())),
        MenuEntry('Display & Screen-Off', chevron: true, onSelect: () => s.nav.push(displayModesMenu())),
        if (s.get<CapabilityModel>().has(Feature.assistantTransport))
          MenuEntry('Voice Assistant', chevron: true, onSelect: () => s.nav.push(voiceAssistantMenu())),
        MenuEntry('Simple Mode (music device)', detail: s.settings.simpleMode ? 'On' : 'Off', onSelect: () {
          s.settings.setSimpleMode(true);
          s.nav.popToRoot();
          s.nav.toast('Simple Mode on — Exit Simple Mode is at the bottom of the menu');
        }),
        MenuEntry('Listening & Privacy', chevron: true, onSelect: () => s.nav.push(listeningMenu())),
        MenuEntry('Music Brain', chevron: true, onSelect: () => s.nav.push(brainSettingsMenu())),
        if (s.get<CapabilityModel>().has(Feature.linkPlay))
          MenuEntry('My Devices', chevron: true, detail: s.get<CapabilityModel>().of(Feature.linkPlay).state == CapState.temporarilyUnavailable ? 'hub offline' : null,
              onSelect: () => s.nav.push(myDevicesMenu())),
        MenuEntry('Clicker', detail: th.clicker ? 'On' : 'Off', onSelect: () => th.setClicker(!th.clicker)),
        MenuEntry('Haptics', detail: th.haptics ? 'On' : 'Off', onSelect: () => th.setHaptics(!th.haptics)),
        MenuEntry('Library', detail: '${lib.songs.length} songs · ${lib.videos.length} videos'),
        MenuEntry('Library Health', chevron: true, detail: switch (s.get<LibraryHealth>().issues.length) { 0 => 'OK', final n => '$n issue${n == 1 ? '' : 's'}' },
            onSelect: () => s.nav.push(libraryHealthMenu())),
        if (hasSampleMusic(s))
          MenuEntry('Remove Sample Music', onSelect: () => s.nav.toast(removeSampleMusic(s)))
        else
          MenuEntry('Add Sample Music', onSelect: () => s.nav.toast(addSampleMusic(s))),
        MenuEntry('Welcome & Help', chevron: true, onSelect: () => s.nav.push(welcomePage())),
        MenuEntry('Controls', chevron: true, onSelect: () => s.nav.push(controlsPage())),
        MenuEntry('Clear Library', chevron: true, onSelect: () => s.nav.push(MenuPage('Clear Library?', (s) => [
              MenuEntry('Cancel', onSelect: s.nav.back),
              MenuEntry('Clear', onSelect: () {
                s.playback.stop();
                s.library.clear();
                s.nav.popToRoot();
                s.nav.toast('Library cleared');
              }),
            ]))),
        MenuEntry('Device Capabilities', chevron: true, onSelect: () => s.nav.push(deviceCapabilitiesPage())),
        MenuEntry('About', chevron: true, onSelect: () => s.nav.push(aboutPage(s))),
        MenuEntry('Open-Source Licences', chevron: true, onSelect: () => s.nav.openLicenses()),
      ];
    });

TextPage aboutPage([AppServices? s]) => TextPage('About', [
      '$appName $appVersion',
      if ((s?.maybe<PersonalText>()?[PersonalField.nickname] ?? '').isNotEmpty) 'Belongs to ${s!.get<PersonalText>()[PersonalField.nickname]}',
      if ((s?.maybe<PersonalText>()?[PersonalField.signature] ?? '').isNotEmpty) s!.get<PersonalText>()[PersonalField.signature],
      'A click-wheel music & video player. No ads. No tracking. No accounts. Your files never leave your device.',
      'Plays MP3, AAC, M4A, FLAC, ALAC, WAV, AIFF, OGG, Opus, WMA, APE, WavPack, DSD and more; MP4, MKV, WebM, AVI, MOV, WMV, FLV, TS/M2TS, MPEG, 3GP and more — powered by libmpv & FFmpeg.',
      'Controls: drag around the wheel to scroll. Center selects; long-press center for options (Play Next, Add to Playlist, Favorites, Lyrics). MENU goes back. ⏮ ⏭ skip, hold to seek. On Now Playing press center to scrub.',
      if (_isIOS) 'Tip: copy media into "On My iPhone › RetroWheel" with the Files app or Finder, then Scan Device.',
      'Keyboard: arrows scroll, Enter selects, Shift+Enter or the Menu key for options, Esc/Backspace back, Space play/pause.',
    ]);


/// The navigation map in plain language (also docs/CONTROLS.md).
TextPage controlsPage() => TextPage('Controls', const [
      'Turn the wheel to move through lists. On Now Playing it changes volume; press centre to switch it to seek and back. A label always shows which.',
      'Centre selects. Hold centre for options. MENU goes back (on Now Playing in seek mode it returns to volume first).',
      '⏯ plays and pauses. ⏭ ⏮ skip; hold them to fast-forward or rewind.',
      'Spin quickly to move 2 or 4 items per notch; turn slowly to move one.',
      'Lists never change the volume or position.',
      'Keyboard: arrows move, Enter selects, Shift+Enter or the Menu key for options, Esc back, Space play/pause, left/right skip (hold to seek).',
      'TV remote: arrows, OK to select, hold OK for options, Back.',
      'The bars at the top right show that something is playing; tap them to open Now Playing.',
    ]);

/// Troubleshooting: everything RetroWheel checked about this device, its
/// audio engine and linked receivers, with reasons and fixes.
MenuPage deviceCapabilitiesPage() => MenuPage('Device Capabilities', (s) {
      final m = s.get<CapabilityModel>();
      final snap = m.snapshot.isEmpty ? m.compute() : m.snapshot;
      String st(Capability c) => switch (c.state) {
            CapState.available => 'yes',
            CapState.unsupported => 'not here',
            CapState.temporarilyUnavailable => 'temporarily unavailable',
          };
      return [
        MenuEntry('This device', detail: '${m.platform}${m.isTv ? ' (TV)' : ''}'),
        MenuEntry('Audio engine', detail: m.dsp.verified ? 'checked' : 'not verified here'),
        for (final c in snap.values)
          MenuEntry(c.feature.label, detail: st(c), chevron: c.reason.isNotEmpty || c.recovery != null,
              onSelect: c.reason.isEmpty && c.recovery == null ? null : () => s.nav.push(TextPage(c.feature.label, [c.reason, if (c.recovery != null) 'What to do: ${c.recovery}'])),
              semanticHint: c.reason),
        if (m.receiverAudio.isNotEmpty) ...[
          const MenuEntry('Linked receivers (as they reported):'),
          for (final e in m.receiverAudio.entries)
            MenuEntry(e.key, detail: 'EQ ${e.value.eq ? 'yes' : 'no'} · spatial ${e.value.spatial ? 'yes' : 'no'}'),
        ],
      ];
    });
