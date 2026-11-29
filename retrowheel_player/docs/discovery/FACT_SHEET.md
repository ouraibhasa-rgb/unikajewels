# Product fact sheet

_Generated from `facts.json` (updated 2026-11-29). Edit the JSON, not this page._

| Field | Value |
|---|---|
| Name | RetroWheel |
| Name status | working name; final name pending trademark checks (docs/NAMING.md) |
| Developer | TO BE CONFIRMED BY OWNER |
| Version | 1.1.0 |
| Release date | not released |
| Price | Free |
| Ads | No |
| In-app purchases | No |
| Account required | No |
| Internet | Not needed for local playback. Used only for features you turn on: hub, Subsonic server, Link & Play, online lyrics. |
| Servers | None required. Device features use a hub you run yourself. |
| Privacy | No ads, no analytics, no tracking, no account. Listening history stays on the device unless you turn on sync to your own hub. |
| Security | Paired devices use Ed25519 keys and signed requests; pairing codes are single-use and short-lived; revocation is immediate. Hub traffic on a local network is authenticated but not encrypted; use a private network for remote access. No external security audit has been done. |
| Support | TO BE CONFIRMED BY OWNER |
| Test builds | Android test APKs are published as GitHub pre-releases of the project repository; not a store release. |

Official downloads: none yet (no store release).

## Platforms

| Platform | Minimum | Status | Note |
|---|---|---|---|
| Android phones and tablets | Android 7.0 (API 24) | **beta** | test builds only; not on Google Play; not tested on physical devices |
| Android TV / Google TV | Android 7.0 (API 24) | **beta** | same APK with TV layout; not tested on TV hardware |
| iPhone and iPad | iOS/iPadOS 15.0 | **planned** | builds unsigned in CI; needs Apple signing and testing |
| macOS | macOS 12.0 | **planned** | built in CI; not distributed |
| Windows | Windows 10 (Flutter requirement) | **planned** | not distributable until the bundled FFmpeg licence is verified |
| Linux | x86_64 with GTK 3 and libmpv | **planned** | built and tested here; no package published |
| Web demo | current Chromium/Firefox/Safari with WebAssembly | **beta** | private preview with sample music; browser codecs only; no device features |
| Samsung Tizen TV | — | **planned** | research only (docs/TV.md) |
| LG webOS TV | — | **planned** | research only (docs/TV.md) |

## Features

| Feature | Status | Note |
|---|---|---|
| Offline playback of your own files | **beta** |  |
| Classic click-wheel controls with touch, keyboard, screen reader and TV-remote alternatives | **beta** |  |
| Playlists (create, edit, reorder, export .m3u) | **beta** |  |
| Local listening insights and explained mixes (on-device) | **beta** |  |
| Music Presets: 10-band EQ, preamp, automatic headroom | **beta** |  |
| Spatial effects (Hall, Room) | **beta** | Linux only; unavailable on Android |
| Themes, Glass, custom colours, backgrounds | **beta** |  |
| Classic skin import (.wsz), colours only | **beta** |  |
| Modern skins (.wal) | **unsupported** |  |
| Personal Music Hub (stream from your own computer/NAS) | **beta** |  |
| Link & Play (phone controls playback on another device such as a TV) | **beta** | tested on one machine over loopback only |
| Synchronized multi-room audio | **unsupported** |  |
| Cloud storage or relay service | **unsupported** |  |
| Lyrics (your files; optional online lookup via LRCLIB) | **beta** |  |
| Wi-Fi transfer from a computer browser (QR/URL + approval code) | **beta** | local network only; authenticated, not encrypted |
| Transfer between two RetroWheel devices | **beta** |  |
| Share to RetroWheel (Android) | **beta** |  |
| Audiobooks: chapters, resume, bookmarks, speed, chapter sleep | **beta** | DRM-free files only |
| Copy-protected (DRM) audiobooks, e.g. Audible .aa/.aax | **unsupported** |  |
| Podcast RSS subscriptions | **planned** |  |
| Mini Player, Dim Music Screen, Simple Mode | **beta** |  |
| Android home-screen widget | **beta** | experimental; untested on real launchers |

## Formats tested

Audio: MP3, AAC/M4A, ALAC, FLAC, WAV, AIFF, CAF, AU, Ogg Vorbis, Opus, WMA, WavPack, AC3, MP2, MKA.

Video: MP4, MOV, MKV (HEVC, AV1), WebM (VP9), AVI, WMV, FLV, MPEG-TS, MPEG-2, Theora, 3GP.

Tested with the libmpv/FFmpeg engine on Linux. Device playback depends on each platform's engine build and was not tested on phones.

## Known limitations

- Not yet tested on physical phones, tablets or TVs.
- Skins: colours only; bitmaps, shapes and modern skins are not supported.
- Spatial effects and volume normalization are unavailable on Android.
- Mixes refresh only while the app is open.
- Hub traffic is not encrypted on the local network.
- Wi-Fi transfer works only while the Transfer screen is open and is not encrypted.

Status meanings: **released** = in an official store; **beta** = works in test builds, not store-released; **planned** = not available to download; **unsupported** = not offered.
