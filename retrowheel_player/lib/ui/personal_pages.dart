import 'package:material_ui/material_ui.dart';

import '../core/personal_text.dart';
import '../core/settings.dart';
import '../nav/nav.dart';
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';
import 'playback_indicator.dart';

PersonalText _pt(AppServices s) => s.get<PersonalText>();

/// Themes › Personal Text.
MenuPage personalTextMenu() => MenuPage('Personal Text', (s) {
      final pt = _pt(s);
      return [
        for (final f in PersonalField.values)
          MenuEntry(f.label, chevron: true, detail: pt[f].isEmpty ? 'Not set' : pt[f], semanticHint: f.help, onSelect: () => s.nav.push(PersonalEditPage(f))),
        MenuEntry('Preview', chevron: true, onSelect: () => s.nav.push(personalPreview(s))),
        if (!pt.isEmpty)
          MenuEntry('Reset Personal Text', chevron: true, onSelect: () => s.nav.push(MenuPage('Reset Personal Text?', (s) => [
                MenuEntry('Cancel', onSelect: s.nav.back),
                MenuEntry('Reset', onSelect: () {
                  _pt(s).reset();
                  s.nav.back();
                  s.nav.toast('Personal text cleared');
                }),
              ]))),
        const MenuEntry('Kept only on this device. Never replaces song details or labels.'),
      ];
    });

TextPage personalPreview(AppServices s) {
  final pt = _pt(s);
  String or(String v) => v.isEmpty ? '(not set)' : v;
  return TextPage('Preview', [
    'Main menu header: ${or(pt[PersonalField.header])}',
    'When the app opens: ${pt.welcomeLine ?? '(nothing shown)'}',
    'Nickname: ${or(pt[PersonalField.nickname])}',
    'Signature (About, and when nothing is playing): ${or(pt[PersonalField.signature])}',
  ]);
}

/// Edits one field with a live preview and a character count.
class PersonalEditPage extends MenuPage {
  PersonalEditPage(this.field) : super(field.label, (s) => const []);
  final PersonalField field;
  String? _draft;

  String get draft => _draft ?? _pt(services)[field];
  String get clean => PersonalText.sanitize(draft, field.maxLength);

  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(
        label: '${field.label} (up to ${field.maxLength})',
        hint: '',
        initial: _pt(services)[field],
        autofocus: true,
        onChanged: (v) {
          _draft = v;
          invalidate();
          nav.refresh();
        },
        onSubmitted: (_) => _save(),
      );

  void _save() {
    _pt(services).set(field, draft);
    nav.back();
    nav.toast(clean.isEmpty ? '${field.label} cleared' : '${field.label} saved');
  }

  @override
  List<MenuEntry> Function(AppServices s) get builder => (s) {
        final n = clean.characters.length;
        final cut = PersonalText.sanitize(draft, 1 << 20).characters.length > field.maxLength;
        return [
          MenuEntry('Save', onSelect: _save),
          MenuEntry('Preview: ${clean.isEmpty ? '(empty)' : clean}'),
          MenuEntry('$n of ${field.maxLength} characters${cut ? ' (the rest is cut)' : ''}'),
          MenuEntry('Clear', onSelect: () {
            _pt(s).set(field, '');
            s.nav.back();
          }),
          MenuEntry(field.help),
        ];
      };
}

/// Settings › Now Playing & Indicator.
MenuPage nowPlayingSettingsMenu() => MenuPage('Now Playing & Indicator', (s) {
      final st = s.settings;
      String ind(IndicatorStyle v) => switch (v) { IndicatorStyle.off => 'Off', IndicatorStyle.compact => 'Compact', IndicatorStyle.full => 'Full' };
      return [
        MenuEntry('Indicator', semanticHint: 'Playback indicator: Off, Compact or Full', detail: ind(st.indicator),
            onSelect: () => st.setIndicator(IndicatorStyle.values[(st.indicator.index + 1) % IndicatorStyle.values.length])),
        if (st.indicator != IndicatorStyle.off && s.playback.hasMedia)
          MenuEntry(switch (indicatorStillReason(s)) { null => 'Bars are moving now', final r => 'Bars are still: $r' }),
        if (st.indicator != IndicatorStyle.off)
          MenuEntry('Show Artwork', semanticHint: 'Artwork thumbnail next to the indicator', detail: st.indicatorArt ? 'On' : 'Off', onSelect: () => st.setIndicatorArt(!st.indicatorArt)),
        MenuEntry('Auto Return', semanticHint: 'Return to Now Playing when idle', detail: st.idleReturnSec == 0 ? 'Off' : '${st.idleReturnSec} s',
            onSelect: () => st.setIdleReturnSec(idleReturnChoices[(idleReturnChoices.indexOf(st.idleReturnSec) + 1) % idleReturnChoices.length])),
        MenuEntry('About the indicator', chevron: true, onSelect: () => s.nav.push(TextPage('Playback Indicator', const [
              'Compact shows small bars at the top right of the screen (tap or select Now Playing to open it). Full adds larger bars on Now Playing.',
              'The bars show that something is playing. They are not a sound meter: RetroWheel does not analyse the audio and never uses the microphone.',
              'They stand still when paused, with Reduce Motion or Simple Mode, with Low-Power Effects, and when the device\'s own "Remove animations" setting is on. This page says which one applies.',
            ]))),
        MenuEntry('About returning', chevron: true, onSelect: () => s.nav.push(TextPage('Return to Now Playing', const [
              'While music or a book is playing and you have not touched the wheel, keys or screen for the chosen time, Now Playing opens. MENU takes you back to where you were.',
              'It waits while you type, edit or pick songs, set up a transfer or pairing, answer a question, use full-screen video, or use a screen reader. It never opens the app or turns the screen on by itself, and does nothing after playback ends.',
            ]))),
      ];
    });
