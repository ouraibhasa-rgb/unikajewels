# Voice assistants: what works, how, and what was tested

RetroWheel never listens. It has no microphone permission, no speech
recognition and no wake word (`test/voice_test.dart` checks the Android
manifest, iOS Info.plist and dependencies). Speech is handled entirely by the
operating system's own assistant, which hands RetroWheel a *media command* or a
*search string*. Every command goes through the same validated playback actions
as the wheel (`VoiceRouter` → `PlaybackController` / `BookStore` / `DeviceApi`),
so the screen, notification, lock screen and wheel always show one state.

## Three different things people call "voice control"

| Situation | What it means | Status |
|---|---|---|
| **Same device** | The assistant on the phone controls RetroWheel playing on that phone | Supported (details below) |
| **Paired receiver** | The assistant on the phone, RetroWheel sends the command to a paired RetroWheel TV/computer you chose in *Voice Assistant → Commands Control* | Supported over the existing pairing; refuses (with a message) if the receiver is unpaired or offline, never silently plays elsewhere |
| **Assistant speaker plays it** | An Echo, Nest or HomePod streams your library itself | **Not supported.** This needs a public streaming service; RetroWheel does not expose your files to the internet |

## Capability matrix

| Assistant / platform | Play, pause, next, previous, resume | "Play *album/artist/playlist/audiobook* on RetroWheel" | How | Shown in app |
|---|---|---|---|---|
| Google Assistant, Android phone/tablet | Yes, while RetroWheel has the active media session | Yes, where the assistant sends a media search to the app: through the media session (`onPlayFromSearch`) while playing, or the `MEDIA_PLAY_FROM_SEARCH` app intent when not; focus extras for album/artist/playlist/genre/title are used | `audio_service` media session (`playFromSearch`, `playFromMediaId`) and an activity intent filter | Settings → Voice Assistant |
| Gemini on Android | Transport through the same system media session where Gemini supports media controls | **Unknown / not claimed.** Google's documentation describes media apps through extensions; RetroWheel is not one | Same session | Mentioned only as "may work" |
| Android TV / Google TV | Yes via the system media session (remote mic button belongs to the TV assistant) | Same as Android where the TV assistant routes media search to apps; not verified on hardware | Same | TV layout → Settings |
| Siri, iPhone/iPad | Yes through system Now Playing ("pause", "next song", "resume") while RetroWheel is the Now Playing app | **No.** Requires `INPlayMediaIntent` / App Intents and the Siri entitlement, not built | `MPRemoteCommandCenter` via `audio_service` | Transport line only |
| Shortcuts (iOS) | System "Play/Pause" media actions | No app-specific actions yet | — | Not shown |
| macOS / Windows / Linux | Media keys and OS media overlay (MPRIS on Linux) | No assistant integration | System media controls | Voice Assistant page hidden (`assistantTransport` unsupported) |
| Web | Browser Media Session keys | No | — | Hidden |
| Alexa (Echo, Fire TV) | No | No | An Alexa Music Skill needs a cloud catalogue/streaming API and Amazon approval | Listed as unsupported in Example Phrases |
| HomePod / Nest speaker playback | No | No | Would require public streaming | Listed as unsupported |

Sources consulted (Nov 2026): Android developer docs for
`MediaSession.Callback.onPlayFromSearch` and `MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH`
focus extras; Apple developer docs for SiriKit media intents (`INPlayMediaIntent`)
and `MPRemoteCommandCenter`; Amazon Alexa Music Skill API documentation; Google
Gemini Apps help pages about media apps.

## How a spoken name is matched (`lib/assistant/voice_commands.dart`)

1. Accents and punctuation are normalised; "play / listen to / put on" and
   "on RetroWheel" are removed. Any script works (tested with Japanese and Arabic).
2. Hints are respected: "the album …", "the playlist …", "the audiobook …",
   "songs by …", "the song …", "genre …", and Android focus extras.
3. Exact match beats starts-with beats contains. If two categories tie the order
   is playlist → album → artist → audiobook → song → genre, and the result says
   "N other matches" so the user knows it was ambiguous.
4. Empty query resumes; "music", "something", "shuffle" shuffles everything.
5. Nothing found: nothing changes, and the assistant gets an error with
   "Couldn't find …" (Android error state).

## Example phrases (tested against the resolver in `test/voice_test.dart`)

These are the phrases the matching code was tested with. Whether the assistant
passes them to RetroWheel unchanged is up to the assistant and was **not**
verified on a physical device in this environment.

- "Hey Google, play the album Night on RetroWheel" → album *Night*
- "Hey Google, play Nova on RetroWheel" → artist *Nova* (shuffled)
- "Hey Google, play my playlist Evening Picks on RetroWheel" → playlist
- "Hey Google, play the audiobook The Long Road on RetroWheel" → resumes the book where you stopped
- "Hey Google, play Coastline on RetroWheel" → song
- "play cafe du soir" → *Café du Soir* (accent-insensitive)
- "Hey Google, play music on RetroWheel" → shuffle all
- "Hey Google / Siri, pause" · "next song" · "previous" · "resume"

## What is mocked and what is real

| Check | Kind | Result |
|---|---|---|
| Resolver phrases, ambiguity, focus extras, Unicode, not-found | Unit test | Pass |
| Router on same device (album, pause, audiobook resume) | Widget test with fake engine | Pass |
| Router to paired receiver online / offline (no fallback) | Test with fake device directory | Pass |
| Voice and wheel at the same moment | Widget test | Pass (one consistent queue, no error) |
| No microphone permission or speech plugin | File checks | Pass |
| Google Assistant / Siri on real phones, locked screen, background | Physical device | **Not done here** (no devices attached to this environment). Checklist below |

### Physical-device checklist (to run before release)

For each of Android phone (Google Assistant), Android TV, iPhone (Siri):
foreground, background, locked, paused, after Bluetooth disconnect; say
pause/resume/next/previous; on Android also "play the album …", an unknown
title, and an ambiguous title; repeat with *Commands Control* set to a paired
receiver, then switch the receiver off and confirm the refusal message.
