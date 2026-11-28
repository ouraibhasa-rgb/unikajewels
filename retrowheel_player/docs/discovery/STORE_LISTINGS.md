# Store listing drafts (not submitted)

Rules checked 28 Nov 2026. Re-check on submission day; both stores change
their rules.
- **App Store:** name 30 chars, subtitle 30 chars, keywords 100 **bytes**
  (comma-separated; don't repeat the app name), promotional text 170 chars
  (not used for search ranking), description 4000 chars.
- **Google Play:** title 30 chars, short description 80 chars, full
  description 4000 chars. No ranking/performance, price or promotional
  wording and no emoji in title, icon or developer name; avoid misleading
  claims such as "best". Play has no keyword field.

Lengths below are checked by `test/discovery_test.dart`.

## Apple App Store (iPhone, iPad) — planned platform

- **Name:** RetroWheel
- **Subtitle:** Your music, offline, by wheel
- **Keywords:** mp3,flac,offline,music player,playlist,equalizer,skins,retro,click wheel,library,local files
- **Category:** Music (secondary: none)
- **Promotional text:** Play the music you own with nostalgic click-wheel controls. Free, no ads, no account. Mixes are made on your device and explain every song.
- **Description:**

RetroWheel is a music player for the songs you already own. Browse your collection with a click wheel, or with touch, the keyboard, VoiceOver or a TV remote, and listen offline.

FREE, NO ADS, NO ACCOUNT
There is nothing to buy and nothing to sign up for. Your music and listening history stay on your device.

YOUR LIBRARY, YOUR WAY
• Add files from the Files app, then browse songs, albums, artists and genres
• Playlists you can create, reorder, rename and export
• Favourites, Up Next, shuffle, repeat and a sleep timer
• Lyrics from your own files, or an optional online lookup you can turn on
• Library Health explains missing or damaged files and helps you fix them

MAKE IT YOURS
• Themes, an optional glass look, custom colours and backgrounds
• Import the colours of a classic .wsz skin you own
• Music Presets: a 10-band EQ with automatic headroom, so boosts don't clip

PRIVATE LISTENING INSIGHTS
Mixes such as On Repeat, Forgotten Favourites and Evening Wind-down are made on your device. Each song comes with a plain explanation, and you can pause, edit or delete your history at any time.

YOUR OTHER DEVICES (OPTIONAL)
Run the free RetroWheel hub on your own computer to stream your collection, and use Link & Play to control playback on another device.

Supported formats depend on the device; see the compatibility page for what has been tested.

- **Screenshot captions (6.9" iPhone, 13" iPad):**
  1. Browse your own music with a click wheel
  2. Albums, artists and playlists, offline
  3. Make it yours: themes and colours
  4. Music Presets with a live sound curve
  5. Mixes that explain every song
  6. No ads. No account. Nothing to buy.
- **Support URL / text:** "Questions or problems? See the help pages or contact us at the support address on the website." (owner to provide URL and address)
- **Release notes (first release):** "First release: click-wheel browsing, playlists, offline playback, Music Presets, themes and local mixes."

## Google Play (phones, tablets, Android TV) — beta builds exist

- **Title:** RetroWheel: Offline Music
- **Short description:** Your own music with nostalgic click-wheel controls. No ads, works offline.
- **Category:** Music & Audio. Tags to pick in Play Console: Music player, Offline.
- **Full description:**

RetroWheel plays the music you already own, with a nostalgic click wheel you can also use by touch, keyboard, TalkBack or a TV remote. No ads, no account, nothing to buy.

YOUR LIBRARY
• Scans your device or adds the files you choose
• Songs, albums, artists, genres, favourites and Up Next
• Playlists: create, reorder, rename, duplicate and export
• Shuffle, repeat, sleep timer, lock-screen and headset controls
• Lyrics from your files, or an optional online lookup
• Library Health finds missing or damaged files and helps you fix them

MAKE IT YOURS
• Themes, optional glass look, custom colours and backgrounds
• Import the colours of a classic .wsz skin you own
• Music Presets: Flat, genre and tone starting points, 10-band EQ and preamp, with automatic headroom to avoid clipping

PRIVATE LISTENING INSIGHTS
Mixes like On Repeat, Forgotten Favourites and Evening Wind-down are made on your phone, with a reason for every song. Pause, edit or delete your history whenever you like.

TV AND OTHER DEVICES (OPTIONAL)
On Android TV, RetroWheel switches to a large-screen layout for your remote. Run the RetroWheel hub on your own computer to stream your collection, and use Link & Play to control music on your TV from your phone.

Formats depend on your device; the compatibility page lists what has been tested. Hall and Room effects are not available on Android.

- **Screenshot captions (phone, 7"/10" tablet, TV 1920×1080):**
  1. Browse your own music with a click wheel
  2. Playlists and albums, offline
  3. Themes, colours and backgrounds
  4. Music Presets with a live sound curve
  5. Mixes that explain every song
  6. A big-screen layout for your TV remote
- **Release notes:** "First release: click-wheel browsing, playlists, offline playback, Music Presets, themes, local mixes and a TV layout."
- **Data safety:** see docs/RELEASE.md §4.

## Localization

Launch language: English. For any additional market, use a professional
translator, then have a native reader check it against the app's actual
strings and the fact sheet. Do not machine-translate the store listing
without review. The app itself is English-only today.
