import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../nav/nav.dart';
import 'menus.dart' show openNowPlaying;
import 'pages/menu_page.dart';
import 'pages/now_playing_page.dart';

/// "Return to Now Playing": after [SettingsController.idleReturnSec]
/// seconds with no input while something is playing, Now Playing is
/// opened on top of the current screen, so MENU goes straight back to
/// where the user was browsing.
///
/// It never acts while: nothing is playing (so it never lands on an empty
/// screen after playback ends), the app is in the background (it does not
/// bring the app forward or wake the display), a screen reader or other
/// accessibility navigation is in use, a text field has focus, or the
/// current screen is exempt ([IdleExempt], a text-entry header, or a
/// confirmation whose title ends with "?").
class IdleReturn {
  IdleReturn(this.s) {
    s.nav.onInteraction = poke;
    s.playback.addListener(_onPlayback);
    s.settings.addListener(_onSettings);
    _playing = s.playback.playing;
    _sec = s.settings.idleReturnSec;
    _schedule();
  }

  final AppServices s;
  Timer? _timer;
  bool _playing = false;
  int _sec = 0;
  bool _resumed = true;

  /// Set by the shell from MediaQuery (TalkBack, VoiceOver, switch access).
  bool accessibleNavigation = false;

  /// For tests and the help page.
  bool get armed => _timer?.isActive ?? false;

  set resumed(bool v) {
    _resumed = v;
    poke();
  }

  void poke() => _schedule();

  void _onPlayback() {
    if (s.playback.playing == _playing) return;
    _playing = s.playback.playing;
    _schedule();
  }

  void _onSettings() {
    if (s.settings.idleReturnSec == _sec) return;
    _sec = s.settings.idleReturnSec;
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (_sec == 0 || !_playing || !_resumed) return;
    _timer = Timer(Duration(seconds: _sec), _fire);
  }

  /// Why the timer is holding off right now (null = it may return).
  String? get blockedBy {
    final top = s.nav.top;
    if (!s.playback.playing) return 'nothing is playing';
    if (!_resumed) return 'the app is in the background';
    if (accessibleNavigation) return 'accessibility navigation is on';
    if (s.nav.fullscreen) return 'full-screen video';
    if (s.nav.stack.any((p) => p is NowPlayingPage)) return 'Now Playing is already open';
    if (top is IdleExempt) return 'this screen is exempt';
    if (top is MenuPage && top.header != null) return 'text entry';
    if (top.title.endsWith('?')) return 'a question is open';
    if (FocusManager.instance.primaryFocus?.context?.widget is EditableText) return 'typing';
    return null;
  }

  void _fire() {
    _timer = null;
    if (blockedBy != null) {
      _schedule(); // try again after another full idle period
      return;
    }
    openNowPlaying(s);
  }

  void dispose() {
    _timer?.cancel();
    if (s.nav.onInteraction == poke) s.nav.onInteraction = null;
    s.playback.removeListener(_onPlayback);
    s.settings.removeListener(_onSettings);
  }
}
