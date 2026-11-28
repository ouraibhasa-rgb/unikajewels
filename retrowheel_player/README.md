# RetroWheel — click-wheel music & video player

An ad-free, offline, fully themeable music **and** video player with a
touch click-wheel interface. One Flutter codebase builds for **Android
(phones, tablets, foldables, Chromebooks, Android TV), iOS/iPadOS, macOS,
Windows, Linux and Web**.

| | |
|---|---|
| Playback engine | libmpv + FFmpeg (via `media_kit`), so it plays virtually every format |
| Audio | MP3, AAC/M4A, FLAC, ALAC, WAV, AIFF, OGG/Vorbis, Opus, WMA, APE, WavPack, DSD (DSF/DFF), AC3/DTS, MKA, AMR, MIDI and more |
| Video | MP4, MKV, WebM, AVI, MOV, WMV, FLV, TS/M2TS, MPEG/VOB, 3GP, OGV, RMVB, HEVC/AV1/VP9 streams and more |
| Ads / tracking | None. The Android release build has no INTERNET permission |
| Themes | 11 presets + every colour slot customizable (HSV editor driven by the wheel or touch) |

## Using it
- **Drag around the wheel** to scroll (spin faster to accelerate). **Center** selects, **MENU** goes back.
- **⏮ / ⏭** skip tracks; **hold** them to rewind or fast-forward. **⏯** plays or pauses.
- **Now Playing:** the wheel sets volume; press center to scrub; long-press center to add a favorite.
- **Videos:** press center (or tap the video) for fullscreen. Double-tap left or right to jump 10 s.
- Touch works everywhere too: tap rows, swipe lists, tap or drag the progress bar.
- Keyboard and TV remote: arrows, Enter, Esc/Back, Space, and media keys.
- **Adding media:** Settings → *Scan Device* (Android/desktop), *Add Folder*, or *Add Files*.
  On iOS, copy files into *Files → On My iPhone → RetroWheel* (or Finder file sharing), then *Scan Device*.
- Background playback with lock-screen and notification controls, headset buttons, and Bluetooth.
  Playback pauses when headphones unplug.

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
test/                            58 unit + widget tests (9 device sizes)
integration_test/                real libmpv playback test across formats
store/                           Play Store icon (512) + feature graphic
```

## Build & test
```bash
flutter pub get
flutter analyze          # 0 issues
flutter test             # 58 tests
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
