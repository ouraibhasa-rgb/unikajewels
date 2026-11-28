import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/skin_import.dart';
import '../theme/skin_store.dart';
import '../theme/wheel_theme.dart';
import 'backgrounds.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

// ------------------------------------------------------------ Winamp skins
MenuPage skinsMenu() => MenuPage('Classic Skins', (s) {
      final store = s.get<SkinStore>();
      return [
        MenuEntry('Import Classic Skin (.wsz)…', icon: Icons.file_open_outlined, onSelect: () => s.run(() async {
              final f = await FilePicker.pickFile(type: FileType.any);
              if (f == null) return 'Cancelled';
              try {
                final skin = importWsz(await f.readAsBytes(), f.name);
                s.nav.push(skinPreview(skin));
                return 'Preview: ${skin.name}';
              } on SkinError catch (e) {
                return e.message;
              }
            })),
        for (final sk in store.skins)
          MenuEntry(sk.theme.name, swatch: sk.theme.body, checked: s.theme.baseTheme.id == 'skin' && s.theme.baseTheme.name == sk.theme.name, chevron: true,
              onSelect: () => s.nav.push(_savedSkin(sk.theme.name))),
        MenuEntry('What Works From Skins', chevron: true, onSelect: () => s.nav.push(skinCompatPage())),
        const MenuEntry('Only import skins you made or have permission to use.'),
        const MenuEntry('Reads the classic Winamp skin format (.wsz). Winamp is a trademark of its owner; RetroWheel is not affiliated with or endorsed by it.'),
      ];
    });

MenuPage skinPreview(ImportedSkin skin) {
  final before = <WheelTheme>[];
  return MenuPage('Preview Skin', (s) => [
        MenuEntry(skin.name, swatch: skin.theme.body),
        MenuEntry(before.isEmpty ? 'Try It On' : 'Trying it on — MENU to cancel', icon: Icons.visibility_outlined, onSelect: () {
          if (before.isEmpty) before.add(s.theme.baseTheme);
          s.theme.apply(skin.theme);
          s.nav.refresh();
        }),
        MenuEntry('Save and Use', icon: Icons.check_rounded, onSelect: () {
          final m = s.get<SkinStore>().save(skin);
          final saved = s.get<SkinStore>().skins.lastOrNull?.theme;
          if (saved != null && m.startsWith('Saved')) s.theme.apply(saved);
          before.clear();
          s.nav.back();
          s.nav.toast(m);
        }),
        MenuEntry('Cancel', onSelect: () {
          if (before.isNotEmpty) s.theme.apply(before.first);
          before.clear();
          s.nav.back();
        }),
        for (final (what, sup, note) in skin.report.items) MenuEntry('$what — ${sup.name}', detail: null, semanticHint: note),
        for (final w in skin.report.warnings) MenuEntry(w),
      ]);
}

MenuPage _savedSkin(String name) => MenuPage(name, (s) {
      final store = s.get<SkinStore>();
      final sk = store.skins.where((x) => x.theme.name == name).firstOrNull;
      if (sk == null) return const [MenuEntry('Deleted')];
      return [
        MenuEntry('Use This Skin', onSelect: () {
          s.theme.apply(sk.theme);
          s.nav.toast('Using $name — Themes › Undo Last Theme Change goes back');
        }),
        MenuEntry('Compatibility Report', chevron: true, onSelect: () => s.nav.push(TextPage('Report', sk.notes))),
        MenuEntry('Delete Skin', onSelect: () {
          final wasActive = s.theme.baseTheme.id == 'skin' && s.theme.baseTheme.name == name;
          store.delete(name);
          if (wasActive) s.theme.apply(WheelPresets.all.first); // safe default
          s.nav.back();
          s.nav.toast(wasActive ? 'Deleted — back to Classic Silver' : 'Deleted');
        }),
      ];
    });

TextPage skinCompatPage() => TextPage('Skin Compatibility', const [
      'Classic skins (.wsz): colours are imported into a RetroWheel theme.',
      'Supported: playlist colours (pledit.txt), main window colour (main.bmp, uncompressed 8/24/32-bit), visualizer accent (viscolor.txt).',
      'Partial: compressed or unusual bitmaps fall back to default colours.',
      'Unsupported: button and slider bitmaps, window shapes (region.txt), cursors, fonts. RetroWheel keeps its own click wheel so it stays usable by touch, keyboard, screen readers and TV remotes.',
      'Unsupported: modern skins (.wal) — they rely on scripts and XML layouts.',
      'Safety: skins are checked before use (size, file count, paths, compression ratio, image size). Programs and scripts inside a skin are refused and never run.',
      'Text that would be hard to read is adjusted for contrast. Undo Last Theme Change restores your previous look.',
    ]);

// --------------------------------------------------------------- Backgrounds
MenuPage backgroundsMenu() => MenuPage('Backgrounds', (s) {
      final st = s.get<BackgroundStore>();
      return [
        for (final z in BgZone.values) MenuEntry(z.label, detail: _kindLabel(st[z].kind), chevron: true, onSelect: () => s.nav.push(backgroundEditor(z))),
        const MenuEntry('Backgrounds are only visual: they never change the music. Animated GIFs stay still with Reduce Motion or Low-Power Effects.'),
      ];
    });

String _kindLabel(BgKind k) => switch (k) {
      BgKind.none => 'Theme default',
      BgKind.color => 'Colour',
      BgKind.gradient => 'Gradient',
      BgKind.image => 'Image',
      BgKind.artwork => 'Album artwork',
    };

const _swatches = [
  Color(0xFF1B1F2A), Color(0xFF223344), Color(0xFF2E5E4E), Color(0xFF6A3D7A), Color(0xFFB0413E),
  Color(0xFFE0A458), Color(0xFFF2F2F2), Color(0xFF000000),
];

MenuPage backgroundEditor(BgZone z) => MenuPage(z.label, (s) {
      final st = s.get<BackgroundStore>();
      final b = st[z];
      void put(BgSpec n) {
        try {
          st.set(z, n);
          s.nav.refresh();
        } on BgError catch (e) {
          s.nav.toast(e.message);
        }
      }

      Color nextColor(Color c) => _swatches[(_swatches.indexWhere((x) => x.toARGB32() == c.toARGB32()) + 1) % _swatches.length];
      String pct(double v) => '${(v * 100).round()}%';
      final hasVisual = b.kind != BgKind.none;
      return [
        MenuEntry('Type', detail: _kindLabel(b.kind), onSelect: () {
          final kinds = [BgKind.none, BgKind.color, BgKind.gradient, if (b.image != null) BgKind.image, BgKind.artwork];
          put(b.copyWith(kind: kinds[(kinds.indexOf(b.kind) + 1) % kinds.length]));
        }),
        MenuEntry('Choose Image or GIF…', icon: Icons.image_outlined, onSelect: () => s.run(() async {
              final f = await FilePicker.pickFile(type: FileType.image);
              if (f == null) return 'Cancelled';
              try {
                final bytes = await validateBackgroundImage(await f.readAsBytes());
                st.set(z, b.copyWith(kind: BgKind.image, image: bytes));
                s.nav.refresh();
                return 'Background set — adjust fit, position and brightness below';
              } on BgError catch (e) {
                return e.message;
              }
            })),
        if (b.kind == BgKind.color || b.kind == BgKind.gradient) MenuEntry('Colour', swatch: b.color, onSelect: () => put(b.copyWith(color: nextColor(b.color)))),
        if (b.kind == BgKind.gradient) MenuEntry('Second Colour', swatch: b.color2, onSelect: () => put(b.copyWith(color2: nextColor(b.color2)))),
        if (b.kind == BgKind.image || b.kind == BgKind.artwork) ...[
          MenuEntry('Fit', detail: BgSpec.fits.entries.firstWhere((e) => e.value == b.fit).key, onSelect: () {
            final f = BgSpec.fits.values.toList();
            put(b.copyWith(fit: f[(f.indexOf(b.fit) + 1) % f.length]));
          }),
          MenuEntry('Position', detail: BgSpec.aligns.entries.firstWhere((e) => e.value == b.align, orElse: () => BgSpec.aligns.entries.first).key, onSelect: () {
            final a = BgSpec.aligns.values.toList();
            put(b.copyWith(align: a[(a.indexOf(b.align) + 1) % a.length]));
          }),
        ],
        if (hasVisual) ...[
          MenuEntry('Brightness', detail: b.brightness == 0 ? 'Normal' : (b.brightness > 0 ? '+' : '') + pct(b.brightness), onSelect: () {
            const steps = [0.0, -0.2, -0.4, -0.6, 0.2, 0.4];
            put(b.copyWith(brightness: steps[(steps.indexWhere((x) => (x - b.brightness).abs() < 0.01) + 1) % steps.length]));
          }),
          MenuEntry('Opacity', detail: pct(b.opacity), onSelect: () {
            const steps = [1.0, 0.8, 0.6, 0.4, 0.2];
            put(b.copyWith(opacity: steps[(steps.indexWhere((x) => (x - b.opacity).abs() < 0.01) + 1) % steps.length]));
          }),
          MenuEntry('Text Protection', detail: pct(b.protection), onSelect: () {
            const steps = [0.35, 0.5, 0.7, 0.0, 0.2];
            put(b.copyWith(protection: steps[(steps.indexWhere((x) => (x - b.protection).abs() < 0.01) + 1) % steps.length]));
          }),
        ],
        MenuEntry('Reset to Theme Default', onSelect: () => put(const BgSpec())),
        if (z == BgZone.display) const MenuEntry('You are looking at the preview: changes show behind this list right away.'),
        const MenuEntry('Video backgrounds are not available yet; use a still image or GIF.'),
      ];
    });
