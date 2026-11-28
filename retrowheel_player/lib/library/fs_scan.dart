// Platform-neutral facade. dart:io (and the tag reader that depends on it)
// is only pulled in on native platforms, so the web build stays clean.
export 'fs_scan_stub.dart' if (dart.library.io) 'fs_scan_io.dart';
