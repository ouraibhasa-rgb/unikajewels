# Verification report

Environment: Linux x86_64 cloud container, Flutter 3.50.1 / Dart 3.x,
system libmpv 0.37 for desktop tests. No physical phones, no iOS/macOS
hardware, no emulator (no KVM), no TV, no second network. Last run: 28 Nov 2026, version 1.1.0+2.

## 1. Automated checks (run, passing)

| Check | Result |
|---|---|
| `flutter analyze` | 0 issues |
| `flutter test` | see the 1.2 section below |
| Real-engine integration test on Linux (`integration_test/formats_test.dart`, Xvfb + PulseAudio null sink) | 4/4 passed |
| Web release build (`flutter build web`) | builds; demo loads and plays in headless Chromium with 0 console errors and 0 external requests |
| Android release build (`flutter build apk --split-per-abi`) | builds (arm64 39.9 MB, armv7 37.2 MB, x86_64 44.7 MB), unsigned locally |
| iOS, macOS, Windows, Linux, Web builds | built by GitHub Actions CI on every push (iOS unsigned) |

### Added 29 Nov 2026 (later): assistants, dial-first home, personal text

- `flutter analyze` 0 issues; `flutter test` 334 passing.
- Assistants (`test/voice_test.dart`, **mocked system assistant**): the
  example phrases resolve to the right album/artist/playlist/audiobook/song;
  ambiguity is reported; accents, Japanese and Arabic match; an unknown
  title changes nothing and returns an error; same-device commands use the
  normal queue and books resume; a paired receiver gets the command and an
  offline one is refused (no silent fallback); voice and wheel at the same
  moment leave one consistent queue; manifest, Info.plist and dependencies
  contain no microphone permission or speech plugin.
- Capabilities: unsupported features hidden per platform; a hub outage
  becomes "temporarily unavailable" with a fix only at a navigation
  boundary; menus keep the highlighted item when entries appear.
- Home (`test/home_test.dart`): idle return after 30 s (default) and reset by
  input; MENU returns to the same list row; no return when paused, off,
  exempt page, text entry, "?" dialogs, accessibility navigation,
  background, or after playback ended; indicator compact/full/off, tap
  opens Now Playing, frozen when paused/reduced motion/low power; long
  titles in Latin, Japanese and Arabic at 320×568 without overflow;
  Personal Text sanitising (bidi overrides, controls, emoji limits),
  editor preview/count, reset; the open Now Playing is remembered.
- **Linux release build** (real libmpv + PulseAudio): header, indicator,
  artwork thumbnail, mode label, destination, book line, restore to Now
  Playing on relaunch, settings and Personal Text editor all checked on
  screen. Fixed: setting labels and explanatory lines were cut off; the
  status-bar indicator was small and dark (read as a signal icon), and
  gave no reason when it stood still (it now says why, e.g. the device's
  "Remove animations" setting). See [UI_REVIEW.md](UI_REVIEW.md).
- **Not verified:** any real assistant (Google Assistant, Gemini, Siri) on a
  phone, locked/background behaviour, TalkBack/VoiceOver with the idle
  timer, battery cost of the indicator on phones. Checklist in
  [ASSISTANTS.md](ASSISTANTS.md).

### Added 29 Nov 2026: transfer, audiobooks, player modes

- `flutter test`: see the final count in the commit message (all passing).
- Transfer (real HTTP on loopback): secret URL, approval code lockout,
  one sender per session, chunked upload with interruption and resume,
  checksum mismatch rejected, duplicates skipped/renamed, traversal and
  bad names, renamed program rejected, oversize (413), low storage (507),
  cancel and idle expiry clean up partial files, device-to-device client,
  JS SHA-256 in the page equals Dart's (node). **Real Chromium** uploaded
  a 12 MB MP3 and a FLAC through the page: byte-identical; a renamed EXE
  was rejected; re-sending showed "already there".
- Audiobooks: classification, natural file order, resume after restart
  with rewind, speed per book and 1× for music, bookmarks, chapters
  (incl. re-read after load), chapter sleep, finished state, exclusion
  from insights and Music Presets. **Real libmpv**: M4B chapters read
  (0 s / 4 s / 9 s), 2× speed halves output length (20.02 → 10.01 s) with
  pitch unchanged (300 Hz).
- Modes: Simple Mode, Dim screen and Mini Player keep queue/position;
  hide-titles setting; Now Playing shows where it plays and from where.
- Bugs found by running the Linux build and fixed: chapters read before
  the file loaded; Transfer stuck on "Starting…" when the system has no
  documents folder; raw socket errors shown in toasts.
- Screenshots of the features: docs/screenshots/features/.

### Added after 1.1: Music Presets, logo, discovery (28 Nov 2026)

- `flutter test`: **289 passed, 0 failed** (see final run in the commit message).
- Real engine (Linux libmpv, Xvfb + PulseAudio): **7/7 passed**, including
  engine-output EQ measurement (within 0.1 dB of the model), a live preset
  switch recorded from the real-time output (−7.58 dB measured, −7.53 dB model)
  and a click check (no peak spike at the switch). Details: docs/AUDIO.md.
- FFmpeg measurements: response within 0.01 dB of the model; Bass Boost
  test signal +4.43 dBFS without headroom vs −3.12 dBFS with it.
- Linux desktop release build launched under Xvfb without a keyring:
  previously aborted with `LibsecretError`; now starts, stores secrets in
  a 0600 file and reports that in the UI.
- Discovery copy checked automatically (test/discovery_test.dart).

### Added in 1.1 (release candidate)

- **External AI removed**: no provider code or endpoints remain (a test
  scans `lib/` for AI endpoints); upgrade migration deletes saved provider
  keys and AI settings but keeps device keys.
- **Library Health** (real temp files): missing, empty, storage unmounted,
  playback failure recorded against the right song, relink keeps
  favourites/playlists, remove never deletes files, issues persist;
  rescans keep songs on unavailable storage.
- **Welcome**: shown once on a fresh install, skipped for upgrades; sample
  music adds no invented history and is removable.
- **Mixes**: custom weekly time via the UI, freshness lowers overlap with
  the previous version, plays bucketed by local hour across time zones.
- **Link & Play** (real hub on 127.0.0.1): validation, guest limits,
  duplicate ids applied once, expiry, stale queue edits refused, acks
  visible only to the sender, rate limits (429), out-of-order state
  ignored, end-to-end play on the player, controller revoked → music keeps
  playing; opt-in default off.
- **TV layout**: auto on TV, D-pad, hold-OK options, dimming and wake.
- **Skins**: colour mapping, contrast fixes, refusal of traversal paths,
  drive paths, DLL/MAKI files, too many entries, modern skins, oversized
  or invalid bitmaps, high-ratio and lying-size zip bombs.
- **Backgrounds**: image validation, per-zone persistence and reset,
  playback/queue/navigation unchanged by look changes, theme undo.

### What the earlier tests cover

- **Classic UI preserved**: root menu, wheel rotation (circular drag), tap
  zones, keyboard/remote keys, touch rows, 9 device sizes + 200% text, every
  theme preset renders, theme changes never reload audio or move navigation.
- **Music foundation**: v1→v1.1 data migration, stable ids independent of
  paths, multi-disc/compilation ordering, genres, search, playlists
  (create/rename/describe/duplicate/export/delete, duplicate detection with
  keep/skip, reorder, remove without deleting files, unavailable tracks
  reported), Up Next editing, sleep timer (duration and end-of-song),
  resume paused at the saved position, LRC/plain lyrics, audio options
  mapped to libmpv with unsupported options reported.
- **Playlist sync**: idempotent, order-independent ops (20 random delivery
  orders + duplicates), concurrent offline edits converge, remove beats
  move, HLC monotonic under clock jumps, malformed ops rejected.
- **Listening intelligence**: pauses and buffering excluded, seeks don't
  credit skipped audio, position glitches capped, re-listened parts counted
  once, private session records nothing, length-aware qualifying plays
  (short/long tracks), restart and repeat-one runs counted as replays,
  incremental profile with clean rebuild after deletion, duplicate device
  events deduplicated, sparse-history explanations, dislikes/exclusions/
  artist limits, changing tastes, explicit-mood-only mixes, target length,
  DST gap/overlap and time-zone changes, missed runs collapse to one,
  refresh never touches the queue, undo/pending versions, history deletion
  clears profile and mixes.
- **Music Brain**: unknown tools, extra args, wrong types and invented
  track/playlist/device ids rejected; no destructive tools exist; tags
  sanitized; keys redacted from every error; bulk changes need
  confirmation; outages, auth errors, rate limits, budgets and
  cancellation never affect playback; notes shared only on opt-in;
  history deletion and disconnect remove data and keys; account
  connections never report success.
- **Devices** (real hub on 127.0.0.1): pairing; reused/expired/wrong codes
  rejected; brute-force lockout; key-proof failure; QR identity pinning;
  approval mode; revoked devices lose API and stream access immediately;
  replayed/tampered requests rejected; spoofed hub responses detected;
  clock skew corrected; unreachable hub reported; Range seeking and 416;
  interrupted download resumes from the exact byte and is SHA-256 checked;
  corrupted file detected; wrong checksum discarded; quota evicts LRU but
  never pinned; Wi-Fi-only respected; handoff accepted/failed/timeout
  (source never double-plays); incoming handoff and ownership loss pause
  the right device; remote commands; offline playlist edits merge after
  reconnection; history sync dedup; hub restart keeps identity; Subsonic
  salted-token auth and stream URLs without the password.
- **Glass**: text ≥ 4.5:1 for every preset over black/white/backdrop;
  opaque fallback for reduced transparency, low power and high contrast;
  wheel position unchanged; album accents readable; expanded panel
  (desktop) vs phones; glass on every size with rotation/resizing.

### Real-engine results (Linux libmpv)

- 27/27 sample formats play: MP3, AAC/M4A, ALAC, FLAC, WAV, AIFF, CAF, AU,
  Ogg Vorbis, Opus, WMA, WavPack, AC3, MP2, MKA; MP4, MOV, MKV (HEVC, AV1),
  WebM (VP9), AVI, WMV, FLV, TS, MPEG-2, Theora, 3GP (H.263).
- Gapless, ReplayGain, EQ and normalization accepted by libmpv; audio keeps
  playing; the next track starts gaplessly without error.
- Hub streaming: an authorized hub stream plays and seeks via HTTP Range.

### Recommendation backtest (`dart run tool/backtest.dart`, rerun 28 Nov 2026)

New columns: *rediscover* (share of picks not played in the month before
the split that were then played) and *overlap* (share also in the previous
refresh). The next balanced refresh overlapped 52/56/64% with the first
(freshness Medium) while keeping a 60–64% hit rate. Forgotten Favourites
scores low (16–32%) on this 120-day synthetic history because few songs
have a 60-day gap; that strategy is untested on realistic long histories.
Rediscovery counts are based on very few songs per seed and are noisy.

### Earlier backtest summary

Synthetic, non-personal listener with a taste change; recommendations built
from the first 80% of history, scored on the last 20% (no future data).
Balanced mix vs baselines (seed 1/2/3): hit rate 68/64/68% (shuffle 16%,
most-played 68–72%, recent 68–88%); artist variety 0.44 (most-played
0.24–0.28); early skips 0.8–3.5%. "Recent" wins raw hits on two seeds by
repeating 100% of last week's songs. These numbers describe listening
behaviour on synthetic data; they say nothing about mood or satisfaction.

### Fixes in this round (tested)

- Click wheel: center/MENU presses with a few pixels of pointer movement
  (mouse, trackpad — the Artifact bug) now register; real drags still only
  scroll. Reproduced in Chromium before the fix, covered by a widget test.
- Lyrics: add from file, paste, or LRCLIB (opt-in), stored per stable id;
  LRCLIB `/api/get` and `/api/search` were queried live once to confirm
  the response format; app tests use a mock.
- Android: volume normalization hidden and never requested (filter absent
  from the Android FFmpeg build).

## 2. Mocked (logic verified, live integration NOT verified)

- OpenSubsonic (mock server)
- Link & Play between two real devices (hub on loopback only)

## 3. Not tested here

- Physical phones/tablets: lock screen, Bluetooth/headset, calls and audio
  focus, Android 13+ permission prompts, background limits, battery.
- iOS/iPadOS/macOS/Windows at runtime (built in CI only).
- Two devices on separate real networks, restrictive NAT, Tailscale.
- LAN discovery (UDP broadcast) between two machines; iOS may need Apple's
  multicast entitlement.
- The Claude Artifact rendering inside the Claude viewer (published; local
  wrapped copy loads, but the viewer's CSP for WebAssembly is unverified).
- Android TV / Google TV hardware (TV layout tested as a widget only);
  Samsung Tizen and LG webOS clients are not built.
- Screen readers (TalkBack, VoiceOver) on real devices.
- Real Winamp skins from the wild (tests use generated skins).
- Transfers over real Wi-Fi between two devices, guest-network isolation, iOS Local Network prompt.
- Lock-screen/headset controls, widget and battery use on phones; TV standby and display-off.
- Large libraries (10,000+ songs), memory and battery over long sessions.
- The Linux integration test needed a local-only change: GitHub downloads
  are blocked in this sandbox, so mimalloc was linked from the system for
  that run (not committed). CI uses the normal static build.
