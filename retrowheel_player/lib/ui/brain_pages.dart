import 'package:material_ui/material_ui.dart';

import '../brain/brain_service.dart';
import '../brain/provider.dart';
import '../brain/providers_http.dart';
import '../nav/nav.dart';
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

BrainService _b(AppServices s) => s.get<BrainService>();

/// Ask Music Brain: free-text requests, transcript, confirmations.
class BrainChatPage extends WheelPage {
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

/// Status cache so menus render synchronously.
final Map<String, ProviderStatus> _status = {};

Future<void> refreshStatuses(AppServices s) async {
  for (final p in _b(s).providers.values) {
    _status[p.id] = await p.status();
  }
  s.nav.refresh();
}

String _badge(ProviderStatus? st) => switch (st?.availability) {
      ProviderAvailability.ready => 'ready',
      ProviderAvailability.needsSetup => 'set up',
      ProviderAvailability.unavailable => 'unavailable',
      null => '…',
    };

MenuPage brainSettingsMenu() {
  var loaded = false;
  return MenuPage('Music Brain', (s) {
    if (!loaded) {
      loaded = true;
      refreshStatuses(s);
    }
    final b = _b(s);
    const order = ['local', 'chatgpt', 'claude_platform', 'openai', 'anthropic', 'ollama', 'app_managed'];
    return [
      MenuEntry('Ask Music Brain', icon: Icons.auto_awesome_rounded, chevron: true, onSelect: () => s.nav.push(BrainChatPage())),
      for (final id in order)
        if (b.providers[id] != null)
          MenuEntry(b.providers[id]!.name,
              checked: b.providerId == id, detail: _badge(_status[id]), chevron: true, onSelect: () => s.nav.push(providerPage(id))),
      MenuEntry('Limits & Usage', chevron: true, onSelect: () => s.nav.push(limitsMenu())),
      MenuEntry('Your Music Notes', chevron: true, detail: b.shareNotes ? 'shared' : 'private', onSelect: () => s.nav.push(_NotesPage())),
      MenuEntry('Delete Music Brain History', onSelect: () {
        b.deleteHistory();
        s.nav.toast('Music Brain history deleted');
      }),
      const MenuEntry('Playback never depends on AI', detail: 'works offline'),
    ];
  });
}

MenuPage providerPage(String id) => MenuPage('Provider', (s) {
      final b = _b(s);
      final p = b.providers[id]!;
      final st = _status[id];
      final byo = id == 'anthropic' || id == 'openai';
      return [
        MenuEntry(p.name, detail: st?.summary ?? 'checking…'),
        if (st?.ready == true)
          MenuEntry(b.providerId == id ? 'In use' : 'Use This Provider', checked: b.providerId == id, onSelect: () {
            b.providerId = id;
            s.nav.toast('Music Brain uses ${p.name}');
          }),
        if (st != null && st.detail.isNotEmpty) MenuEntry('Details', chevron: true, onSelect: () => s.nav.push(TextPage(p.name, st.detail))),
        if (byo && st?.availability != ProviderAvailability.unavailable)
          MenuEntry('Enter API Key…', icon: Icons.key_rounded, chevron: true, onSelect: () => s.nav.push(_KeyPage(id))),
        if (id == 'anthropic' || id == 'openai' || id == 'ollama')
          MenuEntry('Model', detail: switch (p) {
            AnthropicProvider a => a.model,
            OpenAIProvider o => o.model,
            OllamaProvider l => l.model,
            _ => '',
          }, chevron: true, onSelect: () => s.nav.push(_FieldPage(id, 'model'))),
        if (id == 'ollama') MenuEntry('Server Address', detail: (p as OllamaProvider).baseUrl, chevron: true, onSelect: () => s.nav.push(_FieldPage(id, 'url'))),
        MenuEntry('Check Connection', icon: Icons.refresh_rounded, onSelect: () => refreshStatuses(s)),
        if (byo && st?.ready == true)
          MenuEntry('Disconnect & Delete Key', icon: Icons.link_off_rounded, onSelect: () async {
            await b.disconnect(id);
            await refreshStatuses(s);
            s.nav.toast('Key deleted from this device');
          }),
      ];
    });

class _KeyPage extends MenuPage {
  _KeyPage(this.provider) : super('API Key', (s) => const []);
  final String provider;
  String key = '';

  @override
  List<MenuEntry> get entries => [
        MenuEntry('Save Securely', icon: Icons.lock_rounded, onSelect: () async {
          try {
            await _b(services).saveKey(provider, key);
            key = '';
            await refreshStatuses(services);
            nav.back();
            nav.toast('Saved in secure storage (never synced)');
          } catch (e) {
            nav.toast('$e');
          }
        }),
        MenuEntry('Cancel', onSelect: nav.back),
        const MenuEntry('Stored only on this device in the system keychain/keystore.'),
      ];

  @override
  Widget Function(BuildContext)? get header => (c) => _SecretField(onChanged: (v) => key = v);
}

class _SecretField extends StatelessWidget {
  const _SecretField({required this.onChanged});
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).theme.theme;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: TextField(
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: onChanged,
        style: TextStyle(color: t.screenText),
        decoration: InputDecoration(isDense: true, labelText: 'API key', labelStyle: TextStyle(color: t.screenText.withValues(alpha: 0.7)), border: const OutlineInputBorder()),
      ),
    );
  }
}

class _FieldPage extends MenuPage {
  _FieldPage(this.provider, this.field) : super(field == 'url' ? 'Server Address' : 'Model', (s) => const []);
  final String provider;
  final String field;
  String value = '';

  @override
  List<MenuEntry> get entries => [
        MenuEntry('Save', onSelect: () async {
          final v = value.trim();
          if (v.isEmpty) return;
          final p = _b(services).providers[provider];
          final prefs = services.settings.prefs;
          if (field == 'url' && p is OllamaProvider) {
            if (!RegExp(r'^https?://').hasMatch(v)) {
              nav.toast('Address must start with http:// or https://');
              return;
            }
            p.baseUrl = v.replaceAll(RegExp(r'/+$'), '');
            await prefs.setString('brain.ollama.url', p.baseUrl);
          } else {
            switch (p) {
              case AnthropicProvider a:
                a.model = v;
              case OpenAIProvider o:
                o.model = v;
              case OllamaProvider l:
                l.model = v;
            }
            await prefs.setString('brain.model.$provider', v);
          }
          await refreshStatuses(services);
          nav.back();
        }),
        MenuEntry('Cancel', onSelect: nav.back),
      ];

  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(label: field == 'url' ? 'http://host:11434' : 'Model name', hint: '', autofocus: true, onChanged: (v) => value = v);
}

MenuPage limitsMenu() => MenuPage('Limits & Usage', (s) {
      final b = _b(s);
      final now = DateTime.now();
      final p = b.providerId;
      return [
        MenuEntry('Requests Today', detail: '${b.usage.requestsToday(p, now)} / ${b.usage.dailyRequestLimit}'),
        MenuEntry('Tokens This Month', detail: '${b.usage.tokensThisMonth(p, now)} / ${b.usage.monthlyTokenLimit}'),
        MenuEntry('Daily Request Limit', detail: '${b.usage.dailyRequestLimit}', onSelect: () {
          const steps = [20, 50, 100, 250, 1000];
          b.usage.dailyRequestLimit = steps[(steps.indexOf(b.usage.dailyRequestLimit) + 1) % steps.length];
        }),
        MenuEntry('Monthly Token Limit', detail: '${b.usage.monthlyTokenLimit}', onSelect: () {
          const steps = [200000, 500000, 2000000, 10000000];
          b.usage.monthlyTokenLimit = steps[(steps.indexOf(b.usage.monthlyTokenLimit) + 1) % steps.length];
        }),
        const MenuEntry('Costs are billed by your provider account.'),
      ];
    });

class _NotesPage extends MenuPage {
  _NotesPage() : super('Your Music Notes', (s) => const []);
  String? notes;

  @override
  List<MenuEntry> get entries {
    final b = _b(services);
    notes ??= b.preferenceNotes;
    return [
      MenuEntry('Save Notes', onSelect: () {
        b.preferenceNotes = notes ?? '';
        nav.toast('Saved on this device');
      }),
      MenuEntry('Share Notes with AI Provider', detail: b.shareNotes ? 'On' : 'Off', onSelect: () => b.shareNotes = !b.shareNotes),
      const MenuEntry('Signing in to a provider never gives RetroWheel your chats or memory.'),
    ];
  }

  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(label: 'Things you like or avoid', hint: 'e.g. more jazz, no live albums', initial: notes ?? _b(services).preferenceNotes, onChanged: (v) => notes = v);
}
