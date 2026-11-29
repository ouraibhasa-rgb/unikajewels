import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../library/track.dart';
import '../nav/nav.dart';
import '../transfer/transfer.dart';
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

TransferApi _tx(AppServices s) => s.get<TransferApi>();
String _mb(int b) => '${(b / 1048576).toStringAsFixed(b < 10485760 ? 1 : 0)} MB';

MenuPage transferMenu() => MenuPage('Transfer Music', (s) {
      final t = _tx(s);
      return [
        if (!t.supported) MenuEntry(t.unsupportedReason),
        if (t.supported) ...[
          MenuEntry('Receive from a Computer', icon: Icons.computer_rounded, chevron: true, onSelect: () => s.nav.push(ReceivePage())),
          MenuEntry('Receive from Another RetroWheel', icon: Icons.phone_android_rounded, chevron: true, onSelect: () => s.nav.push(ReceivePage(fromDevice: true))),
          MenuEntry('Send to Another RetroWheel', icon: Icons.send_rounded, chevron: true, onSelect: () => s.nav.push(SendConnectPage())),
        ],
        MenuEntry('Import with Files', icon: Icons.folder_open_rounded, onSelect: () => s.run(s.library.addFiles)),
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          const MenuEntry('Tip: in Files or another app, choose Share › RetroWheel.'),
        MenuEntry('Connection Help', chevron: true, onSelect: () => s.nav.push(transferHelpPage())),
      ];
    });

/// Shows the address/QR and approval code while the session is open; the
/// session ends when you leave this screen.
class ReceivePage extends MenuPage with IdleExempt {
  ReceivePage({this.fromDevice = false}) : super('Receive Music', (s) => const []);
  final bool fromDevice;
  bool _started = false;
  String _msg = '';
  VoidCallback? _listener;

  void _ensureStarted() {
    if (_started) return;
    _started = true;
    final t = _tx(services);
    _listener = () => nav.refresh();
    t.addListener(_listener!);
    t.startReceiving().then((m) {
      _msg = m;
      nav.refresh();
    }, onError: (Object e) {
      _msg = 'Could not start receiving: $e';
      nav.refresh();
    });
  }

  @override
  void onLeave() {
    final t = _tx(services);
    if (_listener != null) t.removeListener(_listener!);
    t.stopReceiving();
  }

  @override
  List<MenuEntry> get entries {
    _ensureStarted();
    final t = _tx(services);
    return [
      if (!t.receiving) MenuEntry(t.endReason ?? (_msg.isEmpty ? 'Starting…' : _msg)),
      if (t.receiving && t.locked) const MenuEntry('Too many wrong codes. Leave and reopen this screen for a new session.'),
      for (final f in t.incoming)
        MenuEntry(f.name,
            detail: switch (f.state) {
              'receiving' => '${(f.size == 0 ? 0 : f.received * 100 ~/ f.size)}% of ${_mb(f.size)}',
              'done' => 'saved',
              'duplicate' => 'already here',
              'cancelled' => 'cancelled',
              _ => 'failed',
            },
            semanticHint: f.message),
      if (t.incoming.any((f) => f.state == 'failed'))
        for (final f in t.incoming.where((f) => f.state == 'failed')) MenuEntry('${f.name}: ${f.message}'),
      MenuEntry('Saved to: ${t.savedToLabel}'),
      MenuEntry('Stop Receiving', icon: Icons.stop_circle_outlined, onSelect: () {
        t.stopReceiving();
        nav.back();
      }),
      MenuEntry('Connection Help', chevron: true, onSelect: () => nav.push(transferHelpPage())),
    ];
  }

  @override
  Widget Function(BuildContext)? get header => (context) {
        final t = _tx(services);
        final th = services.theme.theme;
        if (!t.receiving) return const SizedBox.shrink();
        final url = t.urls.isEmpty ? '' : t.urls.first;
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: Column(children: [
            Semantics(
              liveRegion: true,
              label: 'Receiving is on. ${fromDevice ? 'On the other RetroWheel choose Send to Another RetroWheel and enter' : 'On your computer open'} $url and enter the code ${t.approvalCode.split('').join(' ')}',
              child: ExcludeSemantics(
                child: Row(children: [
                  if (url.isNotEmpty) SizedBox(width: 92, height: 92, child: CustomPaint(painter: _QrPainter(url, th.screenText, th.screen))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('● Receiving is on', style: TextStyle(color: th.accent, fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(fromDevice ? 'On the other RetroWheel: Transfer Music › Send to Another RetroWheel' : 'On a computer on the same Wi-Fi, open:',
                          style: TextStyle(color: th.screenText, fontSize: 12)),
                      SelectableText(url.isEmpty ? 'No Wi-Fi address' : url, style: TextStyle(color: th.screenText, fontSize: 12, fontWeight: FontWeight.w600)),
                      Text('Code: ${t.approvalCode.substring(0, 3)} ${t.approvalCode.substring(3)}',
                          style: TextStyle(color: th.screenText, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 2)),
                      Text(t.senderApproved ? 'Connected — receiving files' : 'Ends when you leave this screen', style: TextStyle(color: th.screenText.withValues(alpha: 0.7), fontSize: 11)),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        );
      };
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data, this.fg, this.bg);
  final String data;
  final Color fg, bg;

  @override
  void paint(Canvas canvas, Size size) {
    final qr = QrImage(QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M));
    final n = qr.moduleCount + 4; // quiet zone
    final cell = size.shortestSide / n;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final p = Paint()..color = Colors.black;
    for (var y = 0; y < qr.moduleCount; y++) {
      for (var x = 0; x < qr.moduleCount; x++) {
        if (qr.isDark(y, x)) canvas.drawRect(Rect.fromLTWH((x + 2) * cell, (y + 2) * cell, cell + 0.3, cell + 0.3), p);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}

class SendConnectPage extends MenuPage with IdleExempt {
  SendConnectPage() : super('Send to RetroWheel', (s) => const []);
  String url = '';
  String code = '';
  @override
  List<MenuEntry> get entries => [
        MenuEntry('Connect', icon: Icons.link_rounded, onSelect: () => services.run(() async {
              final m = await _tx(services).connect(url, code);
              if (m.startsWith('Connected')) nav.push(sendFilesMenu());
              return m;
            })),
        const MenuEntry('Enter the address and code shown on the receiving RetroWheel (Transfer Music › Receive from Another RetroWheel).'),
      ];
  @override
  Widget Function(BuildContext)? get header => (c) => Column(children: [
        FieldHeader(label: 'Address (http://…/t/…)', hint: '', autofocus: true, onChanged: (v) => url = v),
        FieldHeader(label: 'Approval code', hint: '', onChanged: (v) => code = v),
      ]);
}

MenuPage sendFilesMenu() => MenuPage('Send Music', (s) {
      final t = _tx(s);
      final localSongs = s.library.songs.where((x) => isLocalPath(x.uri)).toList();
      return [
        if (!t.sending) ...[
          MenuEntry('Send Files…', icon: Icons.upload_file_rounded, onSelect: () => s.run(() async {
                final picked = await FilePicker.pickFiles(type: FileType.any);
                final paths = picked.map((f) => f.path).whereType<String>().toList();
                if (paths.isEmpty) return 'Cancelled';
                return t.sendFiles(paths);
              })),
          if (localSongs.isNotEmpty)
            MenuEntry('Send Current Up Next (${s.playback.queue.where((x) => isLocalPath(x.uri)).length} songs)', onSelect: () => s.run(() => t.sendFiles([for (final x in s.playback.queue) if (isLocalPath(x.uri)) x.uri]))),
        ] else
          MenuEntry('Cancel Sending', icon: Icons.cancel_outlined, onSelect: t.cancelSend),
        for (final o in t.outgoing)
          MenuEntry(o.name, detail: switch (o.state) {
            'sending' => o.size == 0 ? '…' : '${o.sent * 100 ~/ o.size}%',
            'done' => 'sent',
            'duplicate' => 'already there',
            'waiting' => 'waiting',
            'cancelled' => 'cancelled',
            _ => 'failed',
          }, semanticHint: o.message),
      ];
    });

TextPage transferHelpPage() => TextPage('Connection Help', const [
      'Both devices must be on the same Wi-Fi network. Guest networks and some public or office Wi-Fi block devices from seeing each other ("client isolation"); use a home network or a phone hotspot instead.',
      'Keep the Transfer screen open on the receiving device. Phones may pause apps in the background, so receiving stops when you leave the screen or lock the phone.',
      'iPhone/iPad: allow "Local Network" access for RetroWheel when asked (Settings › Privacy & Security › Local Network).',
      'Nothing is opened on your router and nothing goes through the internet. The address works only on your local network and only while the session is open.',
      'Security: the page address is secret and sending needs the approval code (5 tries). Files are checked for name, size, type and a checksum on arrival. The connection itself is not encrypted, so others on the same Wi-Fi could see the files in transit; use a network you trust.',
      'Interrupted? Send the same file again: it continues where it stopped while the session is open.',
      'Copy-protected (DRM) files, such as Audible .aa/.aax or protected iTunes .m4p, are not supported.',
    ]);
