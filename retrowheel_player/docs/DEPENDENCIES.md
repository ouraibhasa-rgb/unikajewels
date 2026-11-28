# Dependencies

Every dependency, why it is here, and what it costs. Versions are the
constraints in `pubspec.yaml`; `pubspec.lock` pins exact versions.

| Package | Purpose | Alternatives considered | License | Platforms | Native requirements | Security / size notes |
|---|---|---|---|---|---|---|
| media_kit, media_kit_video, media_kit_libs_video | Playback engine (libmpv + FFmpeg) for virtually all audio/video formats, gapless, ReplayGain, audio filters | just_audio (fewer formats, no video), video_player (platform codecs only) | MIT (Dart); **bundled libmpv/FFmpeg binaries are LGPL-family** — see note below | Android, iOS, macOS, Windows, Linux, Web (HTML5) | Linux needs system `libmpv` | Largest size cost: ~12 MB per Android ABI for libmpv |
| audio_service | Lock-screen / notification controls, headset & Bluetooth buttons, background playback | flutter background services (lower level) | MIT | Android, iOS, macOS, Web | Android foreground service declared in manifest | — |
| audio_session | iOS/Android audio focus, interruptions, "becoming noisy" (headphones unplugged) | — | MIT | Android, iOS, macOS, Web | — | — |
| permission_handler | Android media permissions | manual platform channels | MIT | All | — | — |
| file_picker | Import files/folders, save exports | platform channels | MIT | All | — | — |
| shared_preferences (+ platform_interface) | Small local settings and stores; in-memory fallback when a browser blocks storage | sqflite / drift (heavier; not needed yet) | BSD-3 | All | — | Not for secrets |
| path_provider | App support / documents folders | — | BSD-3 | All except web | — | — |
| audio_metadata_reader | Tag reading (title, artist, album artist, genre, disc, track, year, lyrics, art) in pure Dart | metadata_god (native Rust) | MIT | All native (dart:io) | none | Tags are treated as untrusted data |
| path | Path handling | — | BSD-3 | All | — | — |
| material_ui | Flutter 3.50's decoupled Material widgets | — | BSD-3 | All | — | — |
| crypto | SHA-1/SHA-256/HMAC/MD5 (stable ids, integrity checks, stream tokens, Subsonic salted token) | cryptography (also used) | BSD-3 | All | none | MD5 only where the Subsonic protocol requires it |
| http | HTTP client for the hub API, Subsonic and LRCLIB lyrics | dio | BSD-3 | All | — | TLS via platform |
| flutter_secure_storage | Subsonic password, device private key | — | BSD-3 | Android (Keystore-backed), iOS/macOS Keychain, Linux libsecret, Windows DPAPI; **not used on web** | Linux build needs `libsecret-1-dev` | Keys never synced or logged |
| cryptography | Ed25519 device identity and request signatures | pointycastle | Apache-2.0 | All (pure Dart) | none | Pure-Dart implementation, adequate for signatures at this request rate |
| connectivity_plus | "Download on Wi-Fi only" | — | BSD-3 | All | — | — |
| archive | Inflate (DEFLATE) for Winamp skin import; zip structure is parsed by our own strict reader | dart:io ZLibDecoder (not on web) | MIT | All (pure Dart) | none | Output is capped per entry; skins are never written to disk or executed |
| integration_test (dev) | Real-engine tests on a desktop/device | — | BSD-3 | — | — | Excluded from release builds |
| fake_async (dev) | Deterministic timer tests | — | Apache-2.0 | — | — | — |

Bundled assets: Roboto (Apache-2.0) for the web build only; demo audio in
`assets/demo` is original, generated with FFmpeg, CC0.

## libmpv / FFmpeg licences — verified and handled

Checked from the shipped binaries and the build projects:

| Platform | mpv | FFmpeg | How verified |
|---|---|---|---|
| Android | LGPL-2.1+ | **LGPL-3.0+** (`--disable-gpl --disable-nonfree --enable-version3`) | configure flags and licence strings read from `libmpv.so` in our APK |
| iOS / macOS | LGPL-2.1+ (`-Dgpl=false`) | LGPL-2.1+ (`--enable-gpl`, `--enable-nonfree` omitted) | media-kit/libmpv-darwin-build README, "default" flavor |
| Linux | system `libmpv` from the distribution | distribution build | your distro's licence |
| Windows | **not verified** | **not verified** | the build repo (archived fork of a project that ships GPL builds) states no licence |
| Web | not used | not used | browser decoders |

No GPL or non-free code is in the Android, iOS or macOS builds, so RetroWheel
itself can use any licence. The LGPL obligations are met by:
- **Notices**: Settings › Open-Source Licences shows every Dart package
  licence plus mpv/FFmpeg/dav1d/Mbed TLS/libxml2 with the full LGPL-2.1,
  LGPL-3.0 and GPL-3.0 texts (`assets/licenses/`).
- **Source offer**: a written offer and links to the exact build scripts
  (`assets/licenses/NATIVE_COMPONENTS.txt`, also in THIRD_PARTY_NOTICES.md).
- **Replaceability**: the libraries are separate shared libraries
  (`libmpv.so`, frameworks), and the app's own source and build steps are
  published, so users can rebuild with a modified library.

Remaining decisions for you:
- **Windows**: before publishing a Windows build, verify the libmpv DLL's
  licence (run `strings libmpv-2.dll | grep -i "license:"`); if it is GPL,
  either release RetroWheel's Windows build under the GPL or rebuild libmpv
  without GPL options.
- **Apple App Store and LGPL-3.0**: only the Android FFmpeg is LGPL-3.0; the
  iOS build is LGPL-2.1, which is widely shipped on the App Store.
- **App licence**: the repository has no licence file for RetroWheel yet.
  Choosing one (e.g. MIT, Apache-2.0 or GPL-3.0) is your decision; any of
  them is compatible with the LGPL components above.

This is a technical compliance check, not legal advice.
