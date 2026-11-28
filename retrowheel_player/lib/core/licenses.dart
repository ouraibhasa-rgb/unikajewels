import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Adds the native components (mpv, FFmpeg …) and bundled assets to the
/// app's Open-Source Licences screen, with full licence texts and the
/// written source offer required by the LGPL.
void registerNativeLicenses() {
  LicenseRegistry.addLicense(() async* {
    Future<String> t(String name) => rootBundle.loadString('assets/licenses/$name');
    final notice = await t('NATIVE_COMPONENTS.txt');
    final lgpl21 = await t('LGPL-2.1.txt');
    final lgpl3 = await t('LGPL-3.0.txt');
    final gpl3 = await t('GPL-3.0.txt');
    final apache = await t('Apache-2.0.txt');
    yield LicenseEntryWithLineBreaks(const ['mpv', 'FFmpeg', 'dav1d', 'Mbed TLS', 'libxml2'], notice);
    yield LicenseEntryWithLineBreaks(const ['mpv', 'FFmpeg (iOS/macOS)'], lgpl21);
    yield LicenseEntryWithLineBreaks(const ['FFmpeg (Android)'], lgpl3);
    // LGPL-3.0 incorporates the GPL-3.0 terms, so its text ships too.
    yield LicenseEntryWithLineBreaks(const ['FFmpeg (Android)'], gpl3);
    yield LicenseEntryWithLineBreaks(const ['Roboto font', 'Mbed TLS'], apache);
    yield const LicenseEntryWithLineBreaks(['RetroWheel demo audio'],
        'Generated programmatically for RetroWheel. CC0 1.0 Universal (public domain dedication).');
  });
}
