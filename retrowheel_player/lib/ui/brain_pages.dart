import 'package:material_ui/material_ui.dart';

import '../brain/brain_service.dart';
import '../nav/nav.dart';
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

BrainService _b(AppServices s) => s.get<BrainService>();

/// Ask Music Brain: free-text requests, transcript, confirmations.
class BrainChatPage extends WheelPage with IdleExempt {
  String draft = '';
  final ScrollController scroll = ScrollController();

  @override
  String get title => 'Music Brain';

  @override
  void onRotate(int steps) {
    if (scroll.hasClients) scroll.jumpTo((scroll.offset + steps * 30).clamp(0, scroll.position.maxScrollExtent));
  }

  @override
  void onCenter() {
    final b = _b(services);
    if (b.pending != null) {
      services.run(() => b.resolvePending(true));
    } else {
      _send();
    }
  }

  @override
  bool onMenu() {
    final b = _b(services);
    if (b.busy) {
      b.cancel();
      return true;
    }
    if (b.pending != null) {
      services.run(() => b.resolvePending(false));
      return true;
    }
    return false;
  }

  void _send() {
    final t = draft.trim();
    if (t.isEmpty || _b(services).busy) return;
    draft = '';
    _b(services).ask(t).whenComplete(nav.refresh);
    nav.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final b = _b(s);
    final t = s.theme.theme;
    return ListenableBuilder(
      listenable: b,
      builder: (context, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
            child: Text('Using: ${b.provider.name}', style: TextStyle(color: t.screenText.withValues(alpha: 0.6), fontSize: 11)),
          ),
          Expanded(
            child: b.transcript.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text('Try: "Make a calm 45-minute playlist", "Play something I loved but haven\'t heard in six months", "Which songs in my Trip playlist aren\'t available offline?"',
                          textAlign: TextAlign.center, style: TextStyle(color: t.screenText.withValues(alpha: 0.7), fontSize: 13)),
                    ),
                  )
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.all(10),
                    itemCount: b.transcript.length,
                    itemBuilder: (context, i) {
                      final l = b.transcript[i];
                      final you = l.who == 'you';
                      final color = switch (l.who) {
                        'you' => t.accent,
                        'action' => t.highlight,
                        'error' => Colors.redAccent,
                        _ => t.screenText,
                      };
                      return Align(
                        alignment: you ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: you ? 0.15 : 0.07),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: color.withValues(alpha: 0.35)),
                          ),
                          child: Text(l.who == 'action' ? '✓ ${l.text}' : l.text, style: TextStyle(color: t.screenText, fontSize: 13)),
                        ),
                      );
                    },
                  ),
          ),
          if (b.busy)
            _Bar(label: 'Thinking… (MENU to cancel)', color: t.screenText, onTap: b.cancel)
          else if (b.pending != null)
            Row(children: [
              Expanded(child: _Bar(label: 'Apply (center)', color: t.accent, onTap: () => s.run(() => b.resolvePending(true)))),
              Expanded(child: _Bar(label: 'Discard (MENU)', color: t.screenText, onTap: () => s.run(() => b.resolvePending(false)))),
            ])
          else
            FieldHeader(
              hint: 'Ask Music Brain…',
              initial: draft,
              onChanged: (v) => draft = v,
              onSubmitted: (_) => _send(),
            ),
        ]);
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.color, required this.onTap});
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.all(6),
            padding: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(border: Border.all(color: color.withValues(alpha: 0.5)), borderRadius: BorderRadius.circular(8)),
            child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
          ),
        ),
      );
}

// ============================================================ settings

MenuPage brainSettingsMenu() => MenuPage('Music Brain', (s) {
      final b = _b(s);
      return [
        MenuEntry('Ask Music Brain', icon: Icons.auto_awesome_rounded, chevron: true, onSelect: () => s.nav.push(BrainChatPage())),
        MenuEntry('What It Can Do', chevron: true, onSelect: () => s.nav.push(TextPage('Music Brain', const [
              'Music Brain runs entirely on this device. It needs no account, no internet and no AI service.',
              'Try: "Make a calm 45-minute playlist", "Play something I loved but haven\'t heard in six months", "Which songs in my Trip playlist aren\'t available offline?", "Find duplicate albums", "Sleep in 30 minutes", "Continue on my TV".',
              'It only uses songs in your library. It never deletes files or changes tags, and it asks before creating or changing playlists.',
            ]))),
        MenuEntry('Delete Music Brain History', onSelect: () {
          b.deleteHistory();
          s.nav.toast('Music Brain history deleted');
        }),
        const MenuEntry('Works offline', detail: 'no account'),
      ];
    });
