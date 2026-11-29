import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/settings.dart';
import '../library/library_controller.dart';
import '../library/playlist_store.dart';
import '../player/playback_controller.dart';
import '../theme/theme_controller.dart';

/// A screen shown inside the player's display. The click wheel drives the
/// top-most page; touch, mouse and keyboard are routed to the same hooks.
abstract class WheelPage {
  late NavController nav;
  AppServices get services => nav.services;

  String get title;

  /// Positive = clockwise (down the list / louder / forward).
  void onRotate(int steps) {}
  void onCenter() {}
  void onCenterLong() {}

  /// Return true to consume MENU instead of navigating back.
  bool onMenu() => false;

  /// Called once when the page leaves the navigation stack (back, or
  /// back to the main menu). Used to end sessions tied to a screen.
  void onLeave() {}

  Widget build(BuildContext context);
}

/// Marker: the page fills the whole window (no device frame or wheel),
/// e.g. the Dim Music Screen. Keys and MENU still work.
mixin FullWindowPage on WheelPage {}

/// Everything a page may need, handed around as one object.
class AppServices {
  AppServices({
    required this.library,
    required this.playback,
    required this.theme,
    required this.settings,
    required this.playlists,
  });

  final LibraryController library;
  final PlaybackController playback;
  final ThemeController theme;
  final SettingsController settings;
  final PlaylistStore playlists;
  late final NavController nav;

  /// Feature modules attach here (insights, brain, devices) so pages can
  /// reach them without widening every constructor.
  final Map<Type, Object> _extras = {};
  void register<T extends Object>(T service) => _extras[T] = service;
  T? maybe<T extends Object>() => _extras[T] as T?;
  T get<T extends Object>() => _extras[T]! as T;

  /// Runs a long action and toasts its result line.
  Future<void> run(Future<String> Function() action) async {
    try {
      nav.toast(await action());
    } catch (e) {
      nav.toast('Error: $e');
    }
  }
}

class NavController extends ChangeNotifier {
  NavController(this.services, WheelPage root) {
    services.nav = this;
    push(root);
    _sources = Listenable.merge([services.library, services.playback, services.theme, services.settings, services.playlists]);
    _sources.addListener(_bump);
  }

  final AppServices services;
  late final Listenable _sources;
  final List<WheelPage> _stack = [];
  int _epoch = 0;
  bool _fullscreen = false;
  String? _toast;
  Timer? _toastTimer;

  /// Changes whenever any underlying data changes; pages key caches on it.
  int get epoch => _epoch;
  List<WheelPage> get stack => List.unmodifiable(_stack);
  WheelPage get top => _stack.last;
  bool get canPop => _stack.length > 1;
  bool get fullscreen => _fullscreen;
  String? get toastMessage => _toast;

  void _bump() {
    _epoch++;
    notifyListeners();
  }

  void refresh() => notifyListeners();

  void push(WheelPage page) {
    page.nav = this;
    _stack.add(page);
    notifyListeners();
  }

  void replace(WheelPage page) {
    page.nav = this;
    _stack.last.onLeave();
    _stack[_stack.length - 1] = page;
    notifyListeners();
  }

  /// MENU button / system back.
  void back() {
    if (_fullscreen) {
      setFullscreen(false);
      return;
    }
    if (top.onMenu()) {
      notifyListeners();
      return;
    }
    if (canPop) {
      _stack.removeLast().onLeave();
      notifyListeners();
    }
  }

  void popToRoot() {
    for (final pg in _stack.sublist(1).reversed) {
      pg.onLeave();
    }
    _stack.removeRange(1, _stack.length);
    notifyListeners();
  }

  void rotate(int steps) {
    top.onRotate(steps);
    notifyListeners();
  }

  void center() {
    top.onCenter();
    notifyListeners();
  }

  void centerLong() {
    top.onCenterLong();
    notifyListeners();
  }

  void setFullscreen(bool v) {
    if (_fullscreen == v) return;
    _fullscreen = v;
    notifyListeners();
  }

  /// Flutter's licence screen (all Dart packages + native components).
  /// Set by the shell, which has a Navigator context.
  void Function()? licensesOpener;
  void openLicenses() => licensesOpener?.call();

  void toast(String message) {
    _toast = message;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      _toast = null;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _sources.removeListener(_bump);
    super.dispose();
  }
}

/// Exposes [AppServices] to the widget tree.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.services;

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.services != services;
}
