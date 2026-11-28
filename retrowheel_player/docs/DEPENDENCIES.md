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
| http | HTTP client for AI providers, hub API, Subsonic | dio | BSD-3 | All | — | TLS via platform |
| flutter_secure_storage | API keys, Subsonic password, device private key | — | BSD-3 | Android (Keystore-backed), iOS/macOS Keychain, Linux libsecret, Windows DPAPI; **not used on web** | Linux build needs `libsecret-1-dev` | Keys never synced or logged |
| cryptography | Ed25519 device identity and request signatures | pointycastle | Apache-2.0 | All (pure Dart) | none | Pure-Dart implementation, adequate for signatures at this request rate |
| connectivity_plus | "Download on Wi-Fi only" | — | BSD-3 | All | — | — |
| integration_test (dev) | Real-engine tests on a desktop/device | — | BSD-3 | — | — | Excluded from release builds |
| fake_async (dev) | Deterministic timer tests | — | Apache-2.0 | — | — | — |

Bundled assets: Roboto (Apache-2.0) for the web build only; demo audio in
`assets/demo` is original, generated with FFmpeg, CC0.

## LGPL note (libmpv / FFmpeg)

media_kit ships prebuilt libmpv and FFmpeg libraries. These are covered by
LGPL-family licences (exact terms depend on the build configuration of
the `media_kit_libs_*` packages). Before store release, confirm the
configuration of the bundled binaries and meet the obligations: include
the licence texts (Flutter's `NOTICES` already collects package licences),
keep the libraries dynamically linked (they are, as `.so`/`.dylib`/`.dll`/
frameworks), and offer the corresponding source. This has not been
legally reviewed.
