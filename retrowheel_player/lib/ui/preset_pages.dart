import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/dsp.dart';
import '../audio/sound_presets.dart';
import '../nav/nav.dart';
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';
import 'widgets/fit_box.dart';

SoundPresets _sp(AppServices s) => s.get<SoundPresets>();

String fmtDb(double v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${v.abs().toStringAsFixed(1)} dB';
String fmtHz(int f) => f >= 1000 ? '${f ~/ 1000} kHz' : '$f Hz';

/// Music Presets (main menu, above Music Brain).
MenuPage musicPresetsMenu() => MenuPage('Music Presets', header: (c) => const ResponseCurve(height: 58), (s) {
      final sp = _sp(s);
      final cur = sp.current;
      if (!sp.caps.eq) {
        return [
          MenuEntry('Not available on this device', semanticHint: sp.caps.note),
          MenuEntry(sp.caps.note),
          const MenuEntry('Music still plays normally.'),
        ];
      }
      return [
        MenuEntry('Now: ${cur.name}${sp.edited ? ' (edited)' : ''}', detail: sp.bypass ? 'bypassed' : null, onSelect: () => s.nav.push(presetDetails(cur))),
        MenuEntry('Compare: Bypass Processing', detail: sp.bypass ? 'On' : 'Off', icon: Icons.compare_arrows_rounded, onSelect: () {
          sp.setBypass(!sp.bypass);
          s.nav.toast(sp.bypass ? 'Bypassed — hearing the unprocessed sound${sp.levelMatch ? ' (level-matched)' : ''}' : 'Processing on: ${cur.name}');
        }),
        MenuEntry('Neutral / Flat', checked: sp.selected.id == 'flat' && !sp.edited, onSelect: () => _choose(s, 'flat')),
        for (final c in const [PresetCategory.genre, PresetCategory.tone, PresetCategory.space])
          MenuEntry(c.label, chevron: true, onSelect: () => s.nav.push(categoryMenu(c))),
        MenuEntry('My Presets', chevron: true, detail: '${sp.personal.length}', onSelect: () => s.nav.push(personalMenu())),
        MenuEntry('Edit Sound', chevron: true, icon: Icons.tune_rounded, onSelect: () => s.nav.push(editSoundMenu())),
        if (sp.edited) ...[
          MenuEntry('Save as New Preset…', chevron: true, onSelect: () => s.nav.push(SavePresetPage())),
          if (!sp.selected.isFactory)
            MenuEntry('Save Changes to "${sp.selected.name}"', onSelect: () => s.nav.toast(sp.saveEdits() ?? 'Saved')),
          MenuEntry('Reset Changes', onSelect: () {
            sp.resetEdits();
            s.nav.toast('Back to ${sp.selected.name}');
          }),
        ],
        MenuEntry('Import Preset…', icon: Icons.file_open_outlined, onSelect: () => s.run(() async {
              final f = await FilePicker.pickFile(type: FileType.any);
              if (f == null) return 'Cancelled';
              final bytes = await f.readAsBytes();
              if (bytes.length > SoundPreset.maxFileBytes) return 'File is too large for a preset';
              try {
                final p = sp.importText(utf8.decode(bytes, allowMalformed: false));
                return 'Imported "${p.name}" to My Presets';
              } on PresetFormatError catch (e) {
                return e.message;
              } on FormatException {
                return 'Not a valid preset file (text encoding)';
              }
            })),
        MenuEntry('Export Current…', icon: Icons.ios_share_rounded, onSelect: () => s.run(() => _export(cur))),
        MenuEntry('Applies To', detail: sp.perOutput ? 'This output' : 'All outputs', chevron: true, onSelect: () => s.nav.push(scopeMenu())),
        MenuEntry('Level-Matched Compare', detail: sp.levelMatch ? 'On' : 'Off', onSelect: () => sp.setLevelMatch(!sp.levelMatch)),
        MenuEntry('What This Device Supports', chevron: true, onSelect: () => s.nav.push(capabilityPage(sp.caps))),
        MenuEntry('How Processing Works', chevron: true, onSelect: () => s.nav.push(howItWorksPage())),
      ];
    });

void _choose(AppServices s, String id) {
  final sp = _sp(s);
  final why = sp.select(id);
  s.nav.toast(why ?? '${sp.selected.name}${sp.headroomDb < 0 ? ' · level lowered ${fmtDb(sp.headroomDb)} to avoid clipping' : ''}');
}

Future<String> _export(SoundPreset p) async {
  final saved = await FilePicker.saveFile(
      dialogTitle: 'Export preset',
      fileName: '${p.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.rwpreset.json',
      bytes: Uint8List.fromList(utf8.encode(p.export())),
      mimeType: 'application/json');
  return saved == null ? 'Export cancelled' : 'Exported "${p.name}"';
}

MenuPage categoryMenu(PresetCategory c) => MenuPage(c.label, header: (c) => const ResponseCurve(height: 58), (s) {
      final sp = _sp(s);
      return [
        for (final p in factoryPresets.where((p) => p.category == c))
          MenuEntry(p.name,
              checked: sp.selected.id == p.id,
              detail: sp.unavailableReason(p) != null ? 'not available' : (sp.selected.id == p.id && sp.edited ? 'edited' : null),
              onSelect: () => _choose(s, p.id),
              onLong: () => s.nav.push(presetDetails(p)),
              semanticHint: 'Hold for details'),
        if (c == PresetCategory.genre || c == PresetCategory.space)
          const MenuEntry('These are starting points to adjust, not correct sound for a genre or device.'),
      ];
    });

MenuPage presetDetails(SoundPreset p) => MenuPage(p.name, (s) {
      final sp = _sp(s);
      final why = sp.unavailableReason(p);
      return [
        if (p.note.isNotEmpty) MenuEntry(p.note),
        if (why != null) MenuEntry(why),
        if (why == null) MenuEntry('Use This Preset', checked: sp.selected.id == p.id, onSelect: () => _choose(s, p.id)),
        MenuEntry('Preamp', detail: fmtDb(p.preampDb)),
        for (var i = 0; i < eqFrequencies.length; i++) MenuEntry(fmtHz(eqFrequencies[i]), detail: fmtDb(p.bands[i])),
        MenuEntry('Automatic headroom', detail: fmtDb(autoHeadroomDb(p))),
        if (p.spatial != null) ...[
          MenuEntry('Room size', detail: '${(p.spatial!.roomSize * 100).round()}% (${p.spatial!.baseDelayMs} ms)'),
          MenuEntry('Decay', detail: '${(p.spatial!.decay * 100).round()}%'),
          MenuEntry('Wet/dry mix', detail: '${(p.spatial!.mix * 100).round()}% wet'),
        ],
        MenuEntry('Duplicate to My Presets', onSelect: () {
          final d = sp.duplicate(p.id);
          s.nav.toast('Saved "${d.name}" in My Presets');
        }),
      ];
    });

MenuPage editSoundMenu() => MenuPage('Edit Sound', header: (c) => const ResponseCurve(height: 58), (s) {
      final sp = _sp(s);
      final cur = sp.current;
      final sp2 = cur.spatial;
      return [
        MenuEntry('Editing: ${cur.name}${sp.selected.isFactory ? ' (saved as a copy)' : ''}'),
        MenuEntry('Preamp', detail: fmtDb(cur.preampDb), chevron: true, onSelect: () => s.nav.push(ValueEditPage(
              title: 'Preamp', unit: 'dB', min: preampMinDb, max: preampMaxDb, step: 0.5,
              read: (s) => _sp(s).current.preampDb, write: (s, v) => _sp(s).setPreamp(v)))),
        for (var i = 0; i < eqFrequencies.length; i++)
          MenuEntry(fmtHz(eqFrequencies[i]), detail: fmtDb(cur.bands[i]), chevron: true, onSelect: () => s.nav.push(ValueEditPage(
                title: '${fmtHz(eqFrequencies[i])} band', unit: 'dB', min: bandMinDb, max: bandMaxDb, step: 0.5,
                read: (s) => _sp(s).current.bands[i], write: (s, v) => _sp(s).setBand(i, v)))),
        MenuEntry('Automatic Headroom', detail: fmtDb(sp.headroomDb), onSelect: () => s.nav.toast(
            sp.headroomDb < 0 ? 'Boosts reach ${fmtDb(-sp.headroomDb - 0.5)}, so the whole sound is lowered ${fmtDb(sp.headroomDb)} to avoid clipping' : 'No boost above 0 dB, so no level change')),
        if (!sp.caps.spatial)
          MenuEntry('Spatial effects: not available', semanticHint: 'Room size, decay and mix need an echo effect this device does not include', onSelect: () => s.nav.toast('This device\'s audio engine has no echo/reverb effect, so room size, decay and mix are unavailable.'))
        else ...[
          MenuEntry('Spatial Effect', detail: sp2 == null ? 'Off' : 'On', onSelect: () => sp.setSpatial(sp2 == null ? const Spatial() : null)),
          if (sp2 != null) ...[
            MenuEntry('Room Size', detail: '${(sp2.roomSize * 100).round()}% · ${sp2.baseDelayMs} ms', chevron: true, onSelect: () => s.nav.push(ValueEditPage(
                  title: 'Room Size', unit: '%', min: 0, max: 100, step: 5,
                  read: (s) => (_sp(s).current.spatial?.roomSize ?? 0) * 100, write: (s, v) => _sp(s).setSpatial(_sp(s).current.spatial?.copyWith(roomSize: v / 100))))),
            MenuEntry('Decay', detail: '${(sp2.decay * 100).round()}%', chevron: true, onSelect: () => s.nav.push(ValueEditPage(
                  title: 'Decay', unit: '%', min: 0, max: 100, step: 5,
                  read: (s) => (_sp(s).current.spatial?.decay ?? 0) * 100, write: (s, v) => _sp(s).setSpatial(_sp(s).current.spatial?.copyWith(decay: v / 100))))),
            MenuEntry('Wet/Dry Mix', detail: '${(sp2.mix * 100).round()}% wet', chevron: true, onSelect: () => s.nav.push(ValueEditPage(
                  title: 'Wet/Dry Mix', unit: '% wet', min: 0, max: 100, step: 5,
                  read: (s) => (_sp(s).current.spatial?.mix ?? 0) * 100, write: (s, v) => _sp(s).setSpatial(_sp(s).current.spatial?.copyWith(mix: v / 100))))),
          ],
        ],
        if (sp.edited) MenuEntry('Reset Changes', onSelect: sp.resetEdits),
        MenuEntry('Return to Flat', onSelect: () => _choose(s, 'flat')),
      ];
    });

MenuPage personalMenu() => MenuPage('My Presets', (s) {
      final sp = _sp(s);
      return [
        for (final p in sp.personal)
          MenuEntry(p.name, checked: sp.selected.id == p.id, chevron: true, onSelect: () => s.nav.push(_personalOptions(p.id)),
              detail: sp.unavailableReason(p) != null ? 'not available' : null),
        if (sp.personal.isEmpty) const MenuEntry('Edit any preset and choose Save as New Preset, or import one.'),
      ];
    });

MenuPage _personalOptions(String id) => MenuPage('Preset', (s) {
      final sp = _sp(s);
      final p = sp.personal.where((x) => x.id == id).firstOrNull;
      if (p == null) return const [MenuEntry('Deleted')];
      return [
        MenuEntry(p.name),
        MenuEntry('Use', checked: sp.selected.id == id, onSelect: () => _choose(s, id)),
        MenuEntry('Edit', chevron: true, onSelect: () {
          if (sp.select(id) == null) s.nav.push(editSoundMenu());
        }),
        MenuEntry('Details', chevron: true, onSelect: () => s.nav.push(presetDetails(p))),
        MenuEntry('Duplicate', onSelect: () => s.nav.toast('Saved "${sp.duplicate(id).name}"')),
        MenuEntry('Rename…', chevron: true, onSelect: () => s.nav.push(_RenamePresetPage(id, p.name))),
        MenuEntry('Export…', onSelect: () => s.run(() => _export(p))),
        MenuEntry('Delete…', chevron: true, onSelect: () => s.nav.push(MenuPage('Delete "${p.name}"?', (s) => [
              MenuEntry('Cancel', onSelect: s.nav.back),
              MenuEntry('Delete Preset', onSelect: () {
                sp.delete(id);
                s.nav.back();
                s.nav.back();
                s.nav.toast('Deleted');
              }),
            ]))),
      ];
    });

MenuPage scopeMenu() => MenuPage('Applies To', (s) {
      final sp = _sp(s);
      return [
        MenuEntry('All Outputs', checked: !sp.perOutput, onSelect: () => sp.setPerOutput(false)),
        MenuEntry(sp.perOutputAvailable ? 'This Output (${sp.outputName})' : 'This Output', checked: sp.perOutput,
            detail: sp.perOutputAvailable ? null : 'not available',
            onSelect: () {
              final why = sp.setPerOutput(true);
              if (why != null) s.nav.toast(why);
            }),
        const MenuEntry('Presets never change on their own. With "This Output", a preset you chose for an output returns when that output is used again.'),
      ];
    });

TextPage capabilityPage(DspCaps c) => TextPage('Supported Here', [
      'Platform: ${c.platform}${c.verified ? '' : ' (not verified on real hardware)'}',
      'EQ (10 bands, 32 Hz–16 kHz, ±12 dB): ${c.eq ? 'yes' : 'no'}',
      'Preamp (−12 to +6 dB) and automatic headroom: ${c.eq ? 'yes' : 'no'}',
      'Spatial effects (Hall, Room, room size, decay, mix): ${c.spatial ? 'yes — simple echo-based simulation' : 'no'}',
      'Peak limiter: ${c.limiter ? 'yes' : 'no — headroom lowers the level instead'}',
      'Smooth changes without restarting the song: ${c.liveUpdate ? 'yes for EQ and preamp; turning spatial on/off may cause a brief gap' : 'no'}',
      c.note,
    ]);

TextPage howItWorksPage() => TextPage('How Processing Works', const [
      'One preset is active at a time. Choosing another replaces it — presets never stack.',
      'Order: preamp and automatic headroom → 10-band EQ → spatial effect (where available) → volume normalization (if on) → limiter (where available).',
      'Automatic headroom: when a curve boosts any frequency, the whole sound is lowered by the highest boost plus 0.5 dB, so it is quieter but does not clip inside the player. Turning a preset on therefore will not make music suddenly louder.',
      'ReplayGain (Sound Check) sets each song\'s level; your preset works on top of it. Volume normalization changes level continuously and can reduce the effect of EQ boosts.',
      'Bypass keeps the same filters at 0 dB, so switching is instant. With Level-Matched Compare on, bypass keeps the headroom reduction, so you compare sound, not loudness.',
      'Headphones and Speakers are generic starting points, not calibrated for your equipment. Genre presets are starting points too.',
      'Hall and Room need an echo effect. Where it is missing they are shown as not available rather than imitated with EQ.',
      'Your device, headphones and system settings (for example Bluetooth codecs, Dolby or system EQ) can also change the sound. RetroWheel cannot control those, cannot guarantee identical sound on different devices, and cannot protect your hearing — keep the volume at a comfortable level.',
      'With Link & Play, the preset runs on the device that plays the audio (for example the TV). The phone only sends the choice and shows what the TV confirmed.',
    ]);

/// Saves the current sound as a personal preset.
class SavePresetPage extends MenuPage {
  SavePresetPage() : super('Save Preset', (s) => const []);
  String name = '';
  @override
  List<MenuEntry> get entries => [
        MenuEntry('Save', onSelect: () {
          final p = _sp(services).saveAsNew(name.isEmpty ? '${_sp(services).current.name} (mine)' : name);
          nav.back();
          nav.toast('Saved "${p.name}" in My Presets');
        }),
        MenuEntry('Cancel', onSelect: nav.back),
      ];
  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(label: 'Preset name', hint: '', initial: '${_sp(services).current.name} (mine)', autofocus: true, onChanged: (v) => name = v);
}

class _RenamePresetPage extends MenuPage {
  _RenamePresetPage(this.id, this.initial) : super('Rename', (s) => const []);
  final String id, initial;
  String name = '';
  @override
  List<MenuEntry> get entries => [
        MenuEntry('Save', onSelect: () {
          if (name.trim().isNotEmpty) _sp(services).rename(id, name);
          nav.back();
        }),
        MenuEntry('Cancel', onSelect: nav.back),
      ];
  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(label: 'Preset name', hint: '', initial: initial, autofocus: true, onChanged: (v) => name = v);
}

/// Numeric editor: wheel/arrow keys step the value, the slider works by
/// touch, and screen readers get the value with its unit and range.
class ValueEditPage extends WheelPage with IdleExempt {
  ValueEditPage({required this.title, required this.unit, required this.min, required this.max, required this.step, required this.read, required this.write});

  @override
  final String title;
  final String unit;
  final double min, max, step;
  final double Function(AppServices s) read;
  final void Function(AppServices s, double v) write;

  double get value => read(services);
  void set(double v) {
    write(services, ((v.clamp(min, max) / step).round() * step).toDouble());
    nav.refresh();
  }

  @override
  void onRotate(int steps) => set(value + steps * step);
  @override
  void onCenter() => nav.back();

  String label(double v) => unit == 'dB' ? fmtDb(v) : '${v.round()} $unit';

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final v = value;
    return LayoutBuilder(builder: (context, box) {
      final base = (box.maxHeight / 10).clamp(11.0, 22.0);
      return Padding(
        padding: EdgeInsets.all(base * 0.6),
        child: FitBox(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label(v), style: TextStyle(color: t.screenText, fontSize: base * 1.8, fontWeight: FontWeight.w700)),
          Text('Range ${label(min)} to ${label(max)} · step ${unit == 'dB' ? '${step.toStringAsFixed(1)} dB' : '${step.round()} $unit'}',
              style: TextStyle(color: t.screenText.withValues(alpha: 0.7), fontSize: base * 0.7)),
          Row(children: [
            IconButton(tooltip: 'Decrease', onPressed: () => set(v - step), icon: Icon(Icons.remove_rounded, color: t.screenText)),
            Expanded(
              child: Slider(
                value: v.clamp(min, max),
                min: min,
                max: max,
                divisions: ((max - min) / step).round(),
                label: label(v),
                semanticFormatterCallback: label,
                activeColor: t.highlight,
                onChanged: set,
              ),
            ),
            IconButton(tooltip: 'Increase', onPressed: () => set(v + step), icon: Icon(Icons.add_rounded, color: t.screenText)),
          ]),
          if (unit == 'dB')
            TextButton(onPressed: () => set(0), child: Text('Set to 0 dB', style: TextStyle(color: t.screenText))),
          Text('Wheel or arrows: adjust · Center: done', style: TextStyle(color: t.screenText.withValues(alpha: 0.6), fontSize: base * 0.65)),
        ])),
      );
    });
  }
}

/// Live frequency-response curve (what you hear, incl. headroom); flat
/// line when bypassed. Decorative for screen readers, which get a summary.
class ResponseCurve extends StatelessWidget {
  const ResponseCurve({super.key, this.height = 60});
  final double height;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final sp = s.maybe<SoundPresets>();
    if (sp == null || !sp.caps.eq) return const SizedBox.shrink();
    final t = s.theme.theme;
    final cur = sp.current;
    final head = sp.headroomDb;
    final peak = sp.bypass ? 0.0 : peakResponseDb(cur) + head;
    return Semantics(
      label: 'Sound curve for ${cur.name}${sp.bypass ? ', bypassed' : ''}. Highest point ${fmtDb(peak)}.',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: SizedBox(
            height: height,
            child: CustomPaint(
              size: Size.infinite,
              painter: _CurvePainter(sp.bypass ? null : cur, head, t.screenText, t.highlight),
            ),
          ),
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.p, this.head, this.fg, this.accent);
  final SoundPreset? p;
  final double head;
  final Color fg, accent;

  @override
  void paint(Canvas canvas, Size size) {
    const range = 15.0; // ±15 dB
    double y(double db) => size.height / 2 - db / range * (size.height / 2 - 2);
    final grid = Paint()
      ..color = fg.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, y(0)), Offset(size.width, y(0)), grid);
    for (final f in eqFrequencies) {
      final x = math.log(f / 20) / math.log(1000) * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid..color = fg.withValues(alpha: 0.07));
    }
    final path = Path();
    for (var i = 0; i <= 120; i++) {
      final f = 20 * math.pow(1000, i / 120).toDouble();
      final db = p == null ? 0.0 : responseDb(p!, f) + head;
      final pt = Offset(i / 120 * size.width, y(db.clamp(-range, range)));
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, Paint()
      ..color = accent
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.p != p || old.head != head || old.fg != fg;
}
