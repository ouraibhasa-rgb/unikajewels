# Release candidate: evidence and checklist

**Nothing has been published or submitted.** Store submission waits for
the owner's explicit instruction. This file lists what is ready, what is
blocked and what must be re-checked against the stores' current rules on
the day of submission (requirements change; the dates below are what was
known when this was written).

## 1. Release gates

| Gate | Status |
|---|---|
| Analyzer clean, automated tests pass | pass (see VERIFICATION.md for the count and commit) |
| Android release APK builds | pass in this environment (unsigned locally; CI signs when `RW_KEYSTORE_*` secrets exist) |
| Android App Bundle (.aab) for Play | built by CI (`RetroWheel.aab`); signed only when the upload-key secrets are set |
| iOS archive (.ipa) | **blocked** — needs a Mac with Xcode, an Apple Developer account and signing; CI builds unsigned only |
| targetSdk | 36 (re-check Play's current target-API rule before upload) |
| Xcode / SDK | re-check Apple's current minimum Xcode/SDK for uploads |
| Background audio declared | Android `FOREGROUND_SERVICE_MEDIA_PLAYBACK` (Play Console declaration needed); iOS `UIBackgroundModes: audio` |
| Permissions minimal | media read, notifications/foreground service, internet (opt-in features), multicast (hub discovery) |
| iOS privacy manifest | added (`ios/Runner/PrivacyInfo.xcprivacy`); run Xcode's privacy report on the archive to include plugin manifests |
| Privacy policy | `PRIVACY.md` — must be hosted at a public URL for both stores |
| Account deletion | not applicable: there are no accounts |
| Payments / ads | none; no billing libraries; no upgrade language (checked) |
| Content rights | only CC0 sample audio is bundled; users import their own files |
| Licences | LGPL texts and source offer in-app (Settings › Open-Source Licences); **Windows builds must not be distributed** until the FFmpeg licence is verified |
| Physical device testing | **not done** — required before production (see TEST_MATRIX.md) |
| Critical issues open | none known in code; untested hardware areas listed below |

Production release must not happen while physical-device testing is
outstanding.

## 2. Store listing drafts

**Short description (≤80 chars):** A click-wheel music & video player. Free, offline, no ads.

**Full description:**
> RetroWheel is a music and video player with a nostalgic click-wheel
> interface. It plays the music already on your device, works offline and
> is completely free: no ads, no subscriptions, no account.
>
> • Plays common audio and video formats (MP3, AAC, FLAC, ALAC, OGG, Opus,
>   WAV and more; MP4, MKV, WebM and more)
> • Playlists, favourites, search, shuffle, repeat, sleep timer, lyrics
> • Mixes made on your device, with a plain explanation for each song
> • Themes, optional Glass look, custom colours and backgrounds, high contrast
> • Works with touch, keyboard, screen readers and TV remotes
> • Optional: stream from your own computer or NAS with the Personal Music
>   Hub, control a TV from your phone with Link & Play
>
> Your listening history stays on your device unless you choose to sync it.

Avoid in listings: "best", "#1", "leading", comparisons to Apple or Winamp
products, claims of playing *every* format.

Screenshots needed: phone (portrait), 7" and 10" tablet, Android TV
(1920×1080), iPhone 6.9" and iPad 13". Capture from real devices.

## 3. Reviewer instructions (both stores)

- No login is required. On first launch choose **Try Sample Music** to add
  six short CC0 songs, then select a song to play.
- Hold the center button (or long-press, or Shift+Enter) for song options.
- MENU (top of the wheel) goes back.
- Background audio: start a song and lock the screen; controls appear on
  the lock screen.
- Device features (hub, Link & Play) need a second device running the hub
  (`dart run bin/hub.dart --music <folder>`); they are optional.

## 4. Privacy declarations (drafts — verify against each form's wording)

- **Google Play Data safety:** no data collected; no data shared. Optional
  features send data only to destinations the user sets up (their own hub
  or Subsonic server) or explicitly turns on (LRCLIB lyrics lookup: song
  title, artist, album, length). Data encrypted in transit: hub traffic on
  a LAN is signed but not encrypted unless a private network is used —
  answer "No" for that path or recommend HTTPS/private networks. No
  account, so no deletion request flow.
- **Apple App Privacy:** Data Not Collected. No tracking.
- **Content rating (IARC):** no user-to-user interaction; lyrics fetched on
  request may contain explicit text.

## 5. Testing tracks and staged rollout

1. Play **internal testing** and **TestFlight internal** with the owner's
   devices; run the physical checks in TEST_MATRIX.md.
2. Play **closed testing** (new personal developer accounts must run a
   closed test with a minimum number of testers for a minimum period
   before production access — check the current numbers in Play Console)
   and **TestFlight external** (needs Beta App Review).
3. Production: Play staged rollout 1% → 5% → 20% → 50% → 100%, at least
   48 h per step. iOS phased release (7 days).
4. Halt criteria: crash-free users below 99%, any data-loss report, any
   playback-stopping regression, store policy warning.

## 6. Incident response

- Halt the staged rollout (Play) / pause phased release (iOS) immediately.
- Store binaries cannot be rolled back: users who updated keep the bad
  build. Fix forward with a higher version code/build number.
- Data safety: every store migration is additive; a bad build must not
  delete libraries or playlists. Keep `library.tracks.v1` etc. readable by
  older and newer builds.
- Communicate in the store listing's "What's new" and the support page.
- Record: version, devices/OS affected, reproduction, root cause, fix,
  regression test added.

## 7. Known issues by severity

| Severity | Issue |
|---|---|
| High | No physical-device testing yet (lock screen, Bluetooth, calls, battery, TalkBack/VoiceOver, Android TV). |
| High | Windows FFmpeg/mpv licence unverified — do not ship Windows builds. |
| Medium | Hub LAN traffic is authenticated but not encrypted; recommend Tailscale/WireGuard for remote use. |
| Medium | Volume normalization unavailable on Android (FFmpeg build lacks the filter); hidden there. |
| Medium | iOS LAN discovery may need Apple's multicast entitlement; manual address entry works without it. |
| Low | Mix refresh happens only while the app is open; missed runs collapse into one. |
| Low | Music Presets: Hall/Room, limiter and normalization unavailable on Android; iOS/macOS/Windows engines not inspected. |
| Low | Linux desktop: wheel shading showed artifacts under a software X server (Xvfb); browser rendering is clean. Verify on a real Linux desktop. |
| Fixed | Linux desktop crashed at start without a system keyring (Secret Service); now falls back to an owner-only file and says so. |
| Fixed | Old AI keys were only deleted in tests; production now passes the credential store so the upgrade removes them. |
| Fixed | Saved audio settings were applied only after visiting the Audio menu; now applied on the first song. |
| Low | Winamp skins import colours only; bitmaps and shapes are not drawn. |
| Low | Video backgrounds and synchronized multi-room audio are not available. |

## 8. Costs

The app needs no server. Owner costs: Google Play one-time developer
registration, Apple Developer Program yearly fee, a domain/web page for the
privacy policy and support, optional Mac hardware for iOS builds. Any future
hosted relay or cloud storage would add bandwidth/storage costs (docs/BACKEND.md);
none is promised as free or unlimited.

## 9. Remaining setup (owner)

- Create the Android upload key and add `RW_KEYSTORE_BASE64`,
  `RW_KEYSTORE_PASSWORD`, `RW_KEY_ALIAS`, `RW_KEY_PASSWORD` as GitHub
  secrets; enrol in Play App Signing.
- Apple: developer account, bundle ID, distribution certificate and
  provisioning profile on a Mac (or CI with an App Store Connect API key).
- Host `PRIVACY.md` and a support contact page.
- Choose the final name (docs/NAMING.md) after trademark checks.
- Decide the app's own licence (docs/DEPENDENCIES.md).
