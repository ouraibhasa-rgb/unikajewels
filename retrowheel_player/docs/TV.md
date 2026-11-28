# TV support

Status key: **built** (code exists, automated tests), **untested** (never
run on that hardware), **planned** (design only).

| Platform | Status | How |
|---|---|---|
| Android TV / Google TV | built, untested on TV hardware | Same Android app. Leanback launcher entry and banner are declared; touch is not required. The app asks Android whether it runs on a TV (`UiModeManager`) and switches to the TV layout. |
| Samsung Tizen TV | planned | Web app (.wgt) built from the shared web client, or flutter-tizen. Not built. |
| LG webOS TV | planned | Web app (.ipk) built from the shared web client. Not built. |

## What the TV layout does (built)

- Full-screen list with ~35% larger text and 5% overscan-safe margins; no
  click wheel. Remote hints along the bottom (also read by TalkBack).
- D-pad: up/down move, **OK** selects on release, **hold OK** opens the
  options menu (Play Next, Add to Playlist, Favourites, Lyrics…), Back goes
  back, ◀/▶ skip (hold to seek), Play/Pause media key.
- Burn-in protection: the content shifts by a few pixels every minute and
  dims to 35% after 5 minutes without input; any key or tap restores it.
  Reduced motion turns the shift off.
- Settings › Appearance › TV Layout: Auto (TV detected) / On / Off.
- Link & Play: turn on *Allow Link & Play on This Device* on the TV, pair it
  with the hub (pairing code; the QR payload is `rwpair://…`), then control
  it from a phone (My Devices › the TV › Link & Play).

## Must be verified on real hardware before claiming support

These are separate checks; passing one says nothing about the others:
background playback when another app opens, screen off / screensaver,
standby and wake, HDMI-CEC volume, Bluetooth headphones, audio output
switching, app switching, cold start time, memory on 2 GB devices, D-pad
focus on every screen, LG Magic Remote pointer, video playback through the
TV's decoder.

Known platform rules: Android TV apps must not require touch and need a
banner (done). Google Play reviews TV apps separately (TV-quality
checklist) and may reject a phone UI shown on a TV.

## Samsung Tizen and LG webOS (planned, not built)

Research notes (November 2026; re-check before starting):

- **Samsung Tizen** — 2026 TVs run Tizen 10 with a Chromium M130 based web
  engine. Web apps are packaged as `.wgt`, signed with a Samsung
  author certificate plus a distributor certificate (Tizen Studio
  Certificate Manager), and submitted through Samsung Apps TV Seller
  Office. Apps that are hidden are paused: background audio is not
  available to ordinary apps, so playback stops when the user leaves.
  flutter-tizen supports TVs from Tizen 6, but RetroWheel's audio engine
  (libmpv via media_kit) has no Tizen build; a Tizen port would need an
  AVPlay-based engine behind the existing `MediaEngine` interface.
- **LG webOS** — Web apps (`.ipk`) built and installed with the webOS TV CLI
  (`ares-package`, `ares-install`), tested with Developer Mode, submitted
  through LG Seller Lounge. Web engines: webOS 22 ≈ Chromium 87, webOS 23 ≈
  94, webOS 24 ≈ 108. The Magic Remote acts as a pointer as well as a
  D-pad, so both must work.
- **Shared plan** — one TV web client built from the Flutter web target
  (the same code that runs the browser demo) acting as a Link & Play
  player: it streams from the hub over the authenticated stream URLs and
  plays through the browser `<audio>`/`<video>` element. Formats are
  limited to what each TV's decoder supports (no libmpv), so files may
  need hub-side transcoding.
- Not attempted here: no Tizen Studio, webOS CLI, certificates or TVs were
  available in this environment.
