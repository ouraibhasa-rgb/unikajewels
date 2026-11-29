import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/demo.dart';
import '../library/library_health.dart';
import '../library/track.dart';
import '../nav/nav.dart';
import 'devices_pages.dart';
import 'transfer_pages.dart' show transferMenu;
import 'book_pages.dart' show booksMenu;
import 'player_modes.dart' show displayModesMenu;
import '../library/library_controller.dart' show ContentType;
import 'menus.dart';
import 'music_pages.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

// ------------------------------------------------------------ Library Health
MenuPage libraryHealthMenu() => MenuPage('Library Health', (s) {
      final h = s.get<LibraryHealth>();
      final list = h.issues;
      final missing = list.where((e) => e.$2.problem == HealthProblem.missing).length;
      return [
        MenuEntry(h.checking ? 'Checking…' : 'Check Now', icon: Icons.fact_check_outlined, onSelect: h.checking ? null : () => s.run(h.check)),
        if (list.isEmpty) const MenuEntry('No problems found. Files that fail to play show up here.'),
        for (final (t, i) in list)
          MenuEntry(t.title, detail: i.problem.label, chevron: true, onSelect: () => s.nav.push(healthIssueMenu(t))),
        if (missing > 0)
          MenuEntry('Remove $missing Missing from Library', icon: Icons.playlist_remove_rounded, chevron: true, onSelect: () => s.nav.push(MenuPage('Remove Missing?', (s) => [
                const MenuEntry('Only the library entries are removed. No files are deleted.'),
                MenuEntry('Cancel', onSelect: s.nav.back),
                MenuEntry('Remove', onSelect: () {
                  final n = s.get<LibraryHealth>().removeAllMissing();
                  s.nav.back();
                  s.nav.toast('Removed $n from the library');
                }),
              ]))),
      ];
    });

MenuPage healthIssueMenu(Track t) => MenuPage(t.title, (s) {
      final h = s.get<LibraryHealth>();
      final i = h.issueFor(t);
      if (i == null) return [const MenuEntry('This item is fine now.')];
      return [
        MenuEntry(i.problem.label),
        MenuEntry(i.problem.help),
        if (i.detail.isNotEmpty) MenuEntry('Details: ${i.detail}'),
        if (isLocalPath(t.uri)) MenuEntry('Location: ${t.uri}'),
        MenuEntry('Try Again', icon: Icons.replay_rounded, onSelect: () {
          h.dismiss(t);
          playFrom(s, [t], 0);
        }),
        if (!kIsWeb && isLocalPath(t.uri))
          MenuEntry('Locate File…', icon: Icons.folder_open_rounded, onSelect: () => s.run(() async {
                final f = await FilePicker.pickFile(type: FileType.any);
                if (f?.path == null) return 'Cancelled';
                final m = await h.relink(t, f!.path!);
                if (h.issueFor(t) == null) s.nav.back();
                return m;
              })),
        MenuEntry('Remove from Library', icon: Icons.remove_circle_outline_rounded, onSelect: () {
          h.removeFromLibrary(t);
          s.nav.back();
          s.nav.toast('Removed from the library (the file was not deleted)');
        }),
        MenuEntry('Ignore for Now', onSelect: () {
          h.dismiss(t);
          s.nav.back();
        }),
      ];
    });

// --------------------------------------------------------------- Sample music
bool hasSampleMusic(AppServices s) => s.library.byStableId(demoTracks().first.stableId) != null;

/// Adds the bundled CC0 sample songs (no listening history is invented).
String addSampleMusic(AppServices s) {
  if (hasSampleMusic(s)) return 'Sample music is already in your library';
  s.library.addTracks(demoTracks());
  return 'Added 6 sample songs (CC0, original recordings)';
}

String removeSampleMusic(AppServices s) {
  final ids = demoTracks().map((t) => t.stableId).toSet();
  final gone = s.library.all.where((t) => ids.contains(t.stableId)).toList();
  for (final t in gone) {
    s.library.remove(t);
  }
  return 'Removed ${gone.length} sample songs';
}

// ----------------------------------------------------------------- Onboarding
const _kOnboarded = 'onboarding.done';

/// Shows Welcome once, on a fresh install with an empty library.
void maybeShowOnboarding(AppServices s) {
  final prefs = s.settings.prefs;
  if (prefs.getBool(_kOnboarded) ?? false) return;
  if (s.library.count > 0) {
    prefs.setBool(_kOnboarded, true); // upgrade from an older version
    return;
  }
  s.nav.push(welcomePage());
}

void _finish(AppServices s) => s.settings.prefs.setBool(_kOnboarded, true);

/// App mark shown on Welcome (decorative; the title says the name).
Widget brandHeader(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ExcludeSemantics(child: Image.asset('assets/brand/logo.png', height: 72, filterQuality: FilterQuality.medium)),
    );

MenuPage welcomePage() => MenuPage('Welcome', header: brandHeader, (s) => [
      const MenuEntry('Free, no ads, no account. Your music stays on your device.'),
      MenuEntry('Try Sample Music', icon: Icons.music_note_rounded, onSelect: () {
        _finish(s);
        s.nav.toast(addSampleMusic(s));
        s.nav.back();
        s.nav.push(nextStepsPage());
      }),
      MenuEntry('Import My Music', icon: Icons.library_add_rounded, chevron: true, onSelect: () {
        _finish(s);
        s.nav.back();
        s.nav.push(MenuPage('Import Music', (s) => [
              if (!kIsWeb) MenuEntry('Scan This Device', icon: Icons.search_rounded, onSelect: () => s.run(s.library.scanDevice)),
              MenuEntry('Choose Files', icon: Icons.add_rounded, onSelect: () => s.run(s.library.addFiles)),
              MenuEntry('Next', chevron: true, onSelect: () {
                s.nav.back();
                s.nav.push(nextStepsPage());
              }),
            ]));
      }),
      MenuEntry('Send Music from a Computer (Wi-Fi)', icon: Icons.wifi_rounded, chevron: true, onSelect: () {
        _finish(s);
        s.nav.back();
        s.nav.push(transferMenu());
      }),
      MenuEntry('How to Use the Wheel', chevron: true, onSelect: () => s.nav.push(wheelHelpPage())),
      MenuEntry('Skip', onSelect: () {
        _finish(s);
        s.nav.back();
      }),
    ]);

MenuPage nextStepsPage() => MenuPage('Get Started', (s) => [
      MenuEntry('1. Play a Song', chevron: true, onSelect: () => s.nav.push(trackList('Songs', (s) => s.library.songs, empty: 'Add music first'))),
      MenuEntry('2. Create a Playlist', chevron: true, onSelect: () => s.nav.push(CreatePlaylistPage())),
      MenuEntry('3. Link a Device (optional)', chevron: true, onSelect: () => s.nav.push(myDevicesMenu())),
      MenuEntry('Audiobooks: resume, chapters, speed', chevron: true, onSelect: () => s.nav.push(booksMenu(ContentType.audiobook))),
      MenuEntry('Listening with the Screen Off', chevron: true, onSelect: () => s.nav.push(displayModesMenu())),
      MenuEntry('Make It Yours: Themes', chevron: true, onSelect: () => s.nav.push(themesMenu())),
      MenuEntry('Done', onSelect: s.nav.popToRoot),
    ]);

TextPage wheelHelpPage() => TextPage('The Wheel', [
      'Drag around the wheel (or use arrow keys / a TV remote) to move through lists.',
      'Center selects. Hold center for options on any song: Play Next, Add to Playlist, Favourites, Lyrics.',
      'MENU goes back. ⏮ ⏭ skip, hold to seek. ▶❙❙ plays and pauses.',
      'Every row can also be tapped directly, and screen readers announce each item.',
    ]);
