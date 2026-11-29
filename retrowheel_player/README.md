# RetroWheel — click-wheel music & video player

An ad-free, offline, fully themeable music **and** video player with a
touch click-wheel interface. One Flutter codebase builds for **Android
(phones, tablets, foldables, Chromebooks, Android TV), iOS/iPadOS, macOS,
Windows, Linux and Web**.

| | |
|---|---|
| Playback engine | libmpv + FFmpeg (via `media_kit`); formats below were checked on Linux, device playback still needs physical testing |
| Audio | MP3, AAC/M4A, FLAC, ALAC, WAV, AIFF, OGG/Vorbis, Opus, WMA, APE, WavPack, DSD (DSF/DFF), AC3/DTS, MKA, AMR, MIDI and more |
| Video | MP4, MKV, WebM, AVI, MOV, WMV, FLV, TS/M2TS, MPEG/VOB, 3GP, OGV, RMVB, HEVC/AV1/VP9 streams and more |
| Ads / tracking / purchases | None. Network is used only for features you turn on (hub, Subsonic, Link & Play, online lyrics) |
| Themes | Presets incl. Classic Silver, Midnight, Monochrome, High Contrast; Glass; album-colour accents; custom colours; Winamp classic skin colours; per-zone backgrounds |

## What's in it

| Area | Where to find it |
|---|---|
| Classic click-wheel UI (default), 15 themes, custom colours | Themes |
| Glass / Classic / Follow System, album-colour accents, reduced transparency, low-power effects, expanded iPad/desktop layout | Themes › Appearance |
| Search, Playlists (Create Playlist, add songs/albums/artists with search, reorder, rename, duplicate, export .m3u, delete), Genres, Up Next | Music |
| Long-press center (Shift+Enter / Menu key) on any song | Play Next, Add to Up Next, Add to Playlist, Favourites, Lyrics, Dislike, Play Less, Don't Recommend, Info |
| Mixes: On Repeat, Morning, Evening Wind-down, Forgotten Favourites, Recent Discoveries, Mood/Activity, Balanced — with schedules, undo, save as playlist | Music › Mixes |
| Your Listening Profile, private session, retention, export, delete, multiple listeners | Settings › Listening & Privacy |
| Sleep timer, gapless, ReplayGain, normalization, EQ | Now Playing options, Settings › Audio |
| Text size, reduce motion, high contrast | Settings › Accessibility |
| Music Brain (built-in, offline, no account or API key) | Music Brain, Settings › Music Brain |
| Library Health (missing/unreadable/damaged files, locate, remove), Welcome with CC0 sample music | Settings › Library Health, Settings › Welcome & Help |
| Link & Play (TV plays, phone controls; opt-in), TV layout with D-pad | My Devices › a device › Link & Play; Settings › Appearance › TV Layout |
| Winamp classic skins (.wsz colours), backgrounds for display/app/side panel, theme undo | Themes › Classic Skins (.wsz), Themes › Backgrounds |
| Transfer Music: Wi-Fi from a computer browser (QR + approval code) or another RetroWheel, Share to RetroWheel (Android), Files import | Transfer Music (main menu) |
| Audiobooks: M4B chapters, resume, bookmarks, speed with pitch kept, chapter sleep; kept out of music shuffle/mixes | Audiobooks (main menu) |
| Mini Player, Dim Music Screen, Background Audio, Simple Mode, home-screen widget (Android), hide titles on lock screen | Now Playing options, Settings › Display & Screen-Off |
| Music Presets: Flat, genre, tone and listening-setup presets; 10-band EQ, preamp, automatic headroom, bypass compare, personal presets with import/export (docs/AUDIO.md) | Music Presets (main menu) |
| Lyrics: import .lrc/.txt, paste, or find online (LRCLIB, opt-in); linked to the song | Song options › Add Lyrics…, Now Playing options, Lyrics screen (center) |
| Open-source licences (incl. mpv/FFmpeg LGPL texts and source offer) | Settings › Open-Source Licences |
| My Devices: pair a hub, play here, continue on another device, remote control, downloads, Prepare for Travel, Subsonic | Settings › My Devices, Now Playing › Play On… |

Headless **Personal Music Hub** for a computer or NAS:
```bash
dart run bin/hub.dart --music ~/Music --name "Home Hub"   # then type: pair
dart build cli -t bin/hub.dart -o build/hub              # native bundle: build/hub/bundle/bin/hub
```

### Platform support

| Capability | Android | iOS/iPadOS | macOS | Windows | Linux | Web |
|---|---|---|---|---|---|---|
| Local playback, formats (libmpv) | ✓ | ✓ | ✓ | ✓ | ✓ (verified) | browser codecs |
| Background & lock-screen controls | ✓ | ✓ | ✓ | — | — | media session (browser) |
| Music Brain offline | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Pairing, streaming, downloads, handoff | ✓ | ✓ | ✓ | ✓ | ✓ (verified) | ✗ (use the app) |
| Host a hub | headless or desktop app | — (background limits) | ✓ | ✓ | ✓ | ✗ |
| Glass appearance | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

"✓" means implemented for that platform; only Linux and web were run here.
See docs/VERIFICATION.md for exactly what was tested.

Docs: `docs/CAPABILITIES.md` (platform matrix), `docs/PLAY_STORE.md` (publishing steps), `docs/screenshots/features/` (feature screenshots), `docs/AUDIO.md` (Music Presets, capability matrix, measurements), `docs/discovery/` (positioning, fact sheet, store drafts, website draft), `SECURITY.md`, `docs/RELEASE.md` (release candidate checklist, store drafts, rollout), `docs/TEST_MATRIX.md`, `docs/REVIEW.md` (feature review), `docs/NAMING.md`, `docs/TV.md`, `docs/VERIFICATION.md` (what was tested), `docs/DEPENDENCIES.md`
(licences, incl. the LGPL note for libmpv/FFmpeg), `docs/BACKEND.md`
(relay, cloud library, operating costs),
`.env.example`, `PRIVACY.md`.

Web demo: `flutter build web --release --no-web-resources-cdn --dart-define=RW_DEMO=true`.
Installing it as an app, offline storage and background audio depend on the
browser; the web build has no device pairing, downloads or API-key storage.

## Project layout
```
lib/
  core/media_formats.dart        format registry (audio/video extensions)
  library/                       Track model, scanner (isolate), library controller
  player/media_engine.dart       engine interface + libmpv implementation
  player/playback_controller.dart queue, shuffle, repeat, seek, volume
  player/system_media.dart       lock screen / notification / audio session
  theme/                         theme model, presets, persistence
  nav/nav.dart                   page stack driven by the wheel
  ui/                            shell (device), click wheel, pages, menus
test/                            224 unit, widget and local-network tests
integration_test/                real libmpv playback test across formats
store/                           Play Store icon (512) + feature graphic
```

## Build & test
```bash
flutter pub get
flutter analyze          # 0 issues
flutter test             # 224 tests
flutter build apk --release        # sideload / test on a device
flutter build appbundle --release  # upload to Play Console

# Real-engine playback test (desktop; plays every file in a folder):
flutter test integration_test/formats_test.dart -d linux \
  --dart-define=MEDIA_DIR=/path/to/samples
```

### Release signing (required before uploading to Play)
```bash
keytool -genkey -v -keystore ~/retrowheel-upload.jks -keyalg RSA -keysize 2048 \
        -validity 10000 -alias upload
```
Create `android/key.properties` (git-ignored, **never commit it**):
```
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=/absolute/path/to/retrowheel-upload.jks
```
Then run `flutter build appbundle --release`. Without `key.properties` the
build falls back to debug signing, which installs fine but **Play will reject it**.
Back up the keystore and passwords somewhere safe. Enrol in *Play App Signing*
when you create the app.

CI (`.github/workflows/retrowheel.yml`) signs automatically if you add the repository secrets
`RW_KEYSTORE_BASE64` (`base64 -w0 retrowheel-upload.jks`), `RW_KEYSTORE_PASSWORD`,
`RW_KEY_ALIAS` and `RW_KEY_PASSWORD`. It also builds iOS (unsigned), macOS,
Windows, Linux and Web on every push.

### iOS / App Store
Requires a Mac with Xcode and an Apple Developer account:
```bash
flutter build ipa --release   # then upload with Xcode Organizer or Transporter
```
Set your Team and bundle identifier (`com.unika.retrowheel`) in Xcode → Runner → Signing.

## Play Console checklist
1. **App details:** name *RetroWheel*; category *Music & Audio*; contains ads → **No**.
2. **Graphics:** `store/play_icon_512.png`, `store/feature_graphic_1024x500.png`, and phone and tablet screenshots taken on your device.
3. **Privacy policy:** host `PRIVACY.md` (e.g. GitHub Pages) and paste the URL.
4. **Data safety:** *No data collected, no data shared.*
5. **Permissions declaration:** `READ_MEDIA_AUDIO`/`READ_MEDIA_VIDEO` are for the app's core
   function (a local media player). Foreground service type *mediaPlayback* is for playing
   audio in the background.
6. **Content rating:** complete the questionnaire (no user-generated content, no network).
7. **Target audience:** 13+ recommended. **Target SDK:** 36.
8. Upload `app-release.aab` to *Internal testing* first, install from the Play link on real
   devices, then promote to Production.

## Design note
RetroWheel's look is an original take on the click-wheel genre. It deliberately uses
its own name, icon, colours and typography, and no third-party trademarks or logos,
which keeps it clear of store-policy and trademark problems.
