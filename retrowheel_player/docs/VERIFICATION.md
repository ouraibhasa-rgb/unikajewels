# Verification report

Environment: Linux x86_64 cloud container, Flutter 3.50.1 / Dart 3.x,
system libmpv 0.37 for desktop tests. No physical phones, no iOS/macOS
hardware, no emulator (no KVM), no AI API keys, no second network.

## 1. Automated checks (run, passing)

| Check | Result |
|---|---|
| `flutter analyze` | 0 issues |
| `flutter test` | **231 passed, 0 failed** |
| Real-engine integration test on Linux (`integration_test/formats_test.dart`, Xvfb + PulseAudio null sink) | 4/4 passed |
| Web release build (`flutter build web`) | builds; demo loads and plays in headless Chromium with 0 console errors and 0 external requests |
| Android release build (`flutter build apk --split-per-abi`) | builds (arm64 37.9 MB, armv7 35.1 MB, x86_64 42.7 MB) |
| iOS, macOS, Windows, Linux, Web builds | built by GitHub Actions CI on every push (iOS unsigned) |

### What the 224 tests cover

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

### Recommendation backtest (`dart run tool/backtest.dart`)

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

- Claude Messages API adapter (request shape, tool loop, refusal, 429/401/529)
- OpenAI Responses API adapter (function calls, invalid JSON)
- Ollama `/api/chat` and status
- OpenSubsonic (mock server)

## 3. Not tested here

- Physical phones/tablets: lock screen, Bluetooth/headset, calls and audio
  focus, Android 13+ permission prompts, background limits, battery.
- iOS/iPadOS/macOS/Windows at runtime (built in CI only).
- Live AI providers, Sign in with ChatGPT, Claude Platform linking (not
  available — see docs/BACKEND.md).
- Two devices on separate real networks, restrictive NAT, Tailscale.
- LAN discovery (UDP broadcast) between two machines; iOS may need Apple's
  multicast entitlement.
- The Claude Artifact rendering inside the Claude viewer (published; local
  wrapped copy loads, but the viewer's CSP for WebAssembly is unverified).
