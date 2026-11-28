# Feature-to-test matrix

Evidence levels: **A** automated test with the real code path, **M**
automated against a mock/fake (fake audio engine, mock HTTP, local hub on
127.0.0.1), **E** emulator, **P** physical device, **—** not tested.
Nothing here was run on a phone, tablet or TV (no hardware or KVM was
available). "Risk" is the impact if it breaks.

| Area | Feature | Risk | Evidence | Where |
|---|---|---|---|---|
| Build | analyze clean, unit/widget suite | high | A | `flutter analyze`, `flutter test` |
| Build | Android release APK builds | high | A | `flutter build apk` (this session) |
| Build | iOS/macOS/Windows builds | high | CI only, unsigned | `.github/workflows/retrowheel.yml` |
| Playback | play/pause/seek/next/shuffle/repeat, queue edits | high | M | controllers_test, essentials_test |
| Playback | real decoding of mp3/flac/ogg/opus/wav/mkv | high | A (Linux libmpv) | integration_test (Linux) |
| Playback | gapless, ReplayGain, EQ, normalization flags | medium | M (option accepted) | essentials_test; audible result untested |
| Playback | lock screen, headset, Bluetooth, audio focus, calls | high | — | needs P |
| Library | scan, import, metadata, compilations, multi-disc | high | M | models_test, essentials_test |
| Library | missing/unreadable/empty/failed files, relink, unmounted storage kept | high | A (real temp files) + M | library_health_test |
| Library | lyrics file/paste/LRCLIB | medium | M | fixes_test |
| Playlists | create/rename/duplicate/export/delete/reorder, dedupe, CRDT merge | high | A | controllers_test, hub_test |
| Intelligence | tracker, profile, mixes, schedules (DST, time zones), freshness, exclusions, private session, deletion | high | A | insights_test, ui_insights_test |
| Intelligence | backtest vs shuffle/most-played/recent | medium | A (synthetic data) | insights_test — synthetic, not user satisfaction |
| Music Brain | local intents, validated tools, confirmation, no external endpoints | medium | A | brain_test |
| Devices | pairing (codes, attempts, approval), signed requests, replay, revocation | high | A (real HTTP on loopback) | hub_test |
| Devices | streaming with Range, downloads resume/verify/quota, handoff, sync | high | A (loopback) | hub_test, devices_test |
| Link & Play | ids, duplicates, expiry, stale edits, roles, acks, rate limits, multiple controllers | high | A (loopback) | link_play_test |
| Link & Play | two physical devices on a real network | high | — | needs P |
| TV | layout, D-pad, hold-OK, burn-in dimming | medium | A (widget) | tv_test |
| TV | Android TV hardware, Tizen, webOS | high | — | not built for Tizen/webOS |
| Interface | every device size, text scale, glass contrast, keyboard | medium | A | ui_test, glass_test |
| Interface | screen readers (TalkBack/VoiceOver) | high | — | semantics labels exist; needs P |
| Music Presets | factory curves, headroom, import/export, persistence, no stacking, per-output gating | high | A | presets_test |
| Music Presets | response vs model (FFmpeg), clipping, live switch, click check, engine output | high | A (FFmpeg + real libmpv on Linux) | presets_test, integration_test |
| Music Presets | phones/TV engines, Bluetooth/route changes, listening tests | medium | — | needs P |
| Skins | .wsz colours; unsafe archive refusal (traversal, executables, bombs) | high | A | look_test |
| Backgrounds | validation, per-zone persistence, playback untouched | medium | A | look_test |
| Persistence | migrations: legacy AI keys removed, older prefs load | high | A | brain_test |
| Performance | 10k+ track libraries, memory, battery, long sessions | medium | — | not measured |

## Reference devices for physical testing (none tested yet)

Pick at least: one low-end Android 10 phone (2–3 GB RAM), one current
Android 15/16 phone, one Android tablet, one Android TV / Google TV
device, the oldest iPhone the minimum iOS supports, a current iPhone, an
iPad. Record model, OS version and build number for every result.
