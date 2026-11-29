# Capability matrix

Updated 29 Nov 2026 (version 1.1.0). **Verified** = exercised here on a real
engine/OS (Linux desktop, x86_64, libmpv; Chromium for web pages).
**Built** = compiled and unit-tested, never run on that platform's
hardware. **Planned / unsupported** as stated. No phone, tablet or TV was
available, so **no TV model has been tested**.

| Capability | Android phone/tablet (7.0+) | Android TV / Google TV | iOS / iPadOS (15+) | macOS (12+) | Windows | Linux | Web demo | Samsung Tizen | LG webOS |
|---|---|---|---|---|---|---|---|---|---|
| Local playback | built | built | built (CI) | built (CI) | built (CI, not distributable) | **verified** | browser codecs | planned | planned |
| Background audio (screen off) | built (foreground service + media session) | built | built (audio background mode) | n/a | n/a | n/a | browser-dependent | not possible for ordinary apps (paused when hidden) | not verified |
| Lock-screen / headset controls | built | built (remote media keys) | built | built (media keys) | — | — | media session | — | — |
| Transfer: receive from a browser | built | built | built (needs Local Network permission) | built | built | **verified** (real Chromium upload) | no | — | — |
| Transfer: device to device | built | built | built | built | built | **verified** (loopback) | no | — | — |
| Transfer: Share/Open with | built (Share sheet) | — | Files app import only (no share extension) | Files import | Files import | Files import | file picker | — | — |
| Audiobooks: M4B chapters | built | built | built | built | built | **verified** | no chapters | — | — |
| Audiobooks: speed with pitch kept | built (mpv scaletempo present in the Android lib) | built | built | built | built | **verified** (2× halves length, pitch unchanged) | browser playbackRate | — | — |
| Music Presets EQ | built (filter verified in APK) | built | built, unverified | built, unverified | built, unverified | **verified** | no | — | — |
| Spatial (Hall/Room) | unsupported (no echo filter) | unsupported | off (unverified) | off | off | **verified** | no | — | — |
| Mini Player (in app) | built | built | built | built | built | **verified** | **verified** | — | — |
| Home-screen widget | built (experimental) | — | not built (would need a WidgetKit extension) | — | — | — | — | — | — |
| Dim Music Screen | built (window brightness + keep-on while open) | built (app-drawn black; panel stays on) | built (black screen only; no brightness control) | app-drawn only | app-drawn only | **verified** (app-drawn) | app-drawn | — | — |
| System always-on display | via standard media session only, manufacturer-dependent | — | via lock screen media controls | — | — | — | — | — | — |
| TV layout (D-pad, hold OK) | — | built | — | — | — | **verified** (forced on) | — | planned | planned |
| Link & Play receiver | built | built | built | built | built | **verified** (loopback) | no | planned | planned |
| Simple Mode | built | built | built | built | built | **verified** | **verified** | — | — |
| Voice assistant transport (pause/next/resume) | built (media session; Google Assistant) | built | built (system Now Playing; Siri) | media keys only | media keys only | MPRIS media keys | media session keys | — | — |
| Voice "play *name* on RetroWheel" | built (`playFromSearch`), not verified on a phone | built, not verified | **not built** (needs SiriKit media intent + entitlement) | — | — | — | — | — | — |
| Alexa / Echo / Nest / HomePod playback | unsupported | unsupported | unsupported | — | — | — | — | — | — |
| Playback indicator (Off/Compact/Full) | built | built | built | built | built | **verified** | built | — | — |
| Audio-reactive visualizer | unsupported everywhere (no signal analysis; never the microphone) | | | | | | | | |
| Return to Now Playing (idle) | built | built | built | built | built | **verified** (tests + Linux build) | built | — | — |
| Personal Text | built | built | built | built | built | **verified** | built | — | — |

In the app, *Settings › Device Capabilities* shows the same model for the
device in hand, with reasons and fixes; unsupported items are hidden from the
normal menus, temporary problems (for example the hub being offline) stay
visible with what to do. Assistant details: [ASSISTANTS.md](ASSISTANTS.md).
Controls: [CONTROLS.md](CONTROLS.md).

## Not verified anywhere (needs physical devices)

Battery use screen-off vs Dim screen; lock-screen and headset behaviour;
Bluetooth and output-route changes; app suspension, standby and deep
sleep on TVs; HDMI-CEC; guest/isolated Wi-Fi with real routers; iOS Local
Network permission prompt; Android 13+ media permission prompts; large
transfers to phone storage; widget on real launchers.

## Honest notes

- An app-drawn black screen is not the panel switching off, and neither
  is claimed to save power without measurement.
- No claim is made that playback continues in TV standby or deep sleep.
- RetroWheel never requests overlay or accessibility-service permissions
  and does not replace the device lock screen.
