# Music Presets: audio processing

Main menu › **Music Presets** (directly above Music Brain). Free, offline,
no account.

## How it works

The player is libmpv + FFmpeg (media_kit). Presets are an FFmpeg filter
chain set on the engine (`af=@rwdsp:lavfi=[…]`), in this order:

1. **Preamp + automatic headroom**: an `equalizer` band at 1 kHz with
   Q 0.001, which acts as a flat gain. Measured with FFmpeg: within 0.02 dB
   of the set gain from 20 Hz to 20 kHz at 44.1, 48 and 96 kHz. It is used
   because the Android engine has no `volume` filter.
2. **10-band EQ**: `equalizer` (RBJ peaking biquad), Q 1.41 (≈1 octave), at
   32, 64, 125, 250, 500 Hz and 1, 2, 4, 8, 16 kHz. Range ±12 dB in 0.5 dB
   steps; preamp −12 to +6 dB.
3. **Spatial effect** (only where available): `aecho` with 4 taps. Room size
   0–100 % sets the first reflection at 12–80 ms (taps at ×1, ×1.7, ×2.6, ×3.7);
   decay and wet/dry mix scale the tap levels. The output gain is normalised
   so the worst-case sum stays at the dry level. This is a simple echo-based
   room simulation, not convolution reverb.
4. Volume normalization (`dynaudnorm`), if turned on and available.
5. **Limiter** (`alimiter`, ceiling 0.97, auto-level off), only where available.

**Automatic headroom.** The app computes the combined response of all bands
(the same RBJ formulas FFmpeg uses) from 20 Hz to 20 kHz. If the curve rises
above 0 dB, the whole sound is lowered by that peak plus 0.5 dB. The screen
shows the amount (for example "level lowered −7.1 dB"). Turning a preset on
therefore never makes music suddenly louder. This avoids clipping inside the
player only; it cannot control the system volume, Bluetooth devices,
amplifiers or hearing safety.

**Live changes.** The bands are always in the chain (at 0 dB when unused),
so choosing another preset, moving a slider or bypassing only sends
`af-command … g <gain>` to the running filters: no restart and no gap.
Turning a spatial effect on or off changes the chain itself, which can cause
a brief gap.

**Low sample rates.** FFmpeg refuses a band at or above half the sample
rate, which would disable the whole chain. The engine reports each file's
sample rate, and bands above 45 % of it are left out for that file. For
example, the 16 kHz band is skipped for 22.05 kHz and 32 kHz files.

**Bypass and comparison.** Bypass keeps the same filters at 0 dB, so
switching is instant. With *Level-Matched Compare* on (the default), bypass
keeps the headroom reduction, so you compare sound rather than loudness.

**No stacking, no silent changes.** One preset is active at a time.
Factory presets never change; edits are kept as an unsaved edit and can be
saved as a personal copy. Presets never change because of mood or any
other guess. Per-output presets switch only if you chose "This Output", and
only on devices that report a real output name. libmpv reports `auto` on
Android and in most setups, so there it stays one global setting and the
app says so.

## Factory presets (exact parameters)

Gains are in dB. Headroom is the automatic reduction for a 48 kHz file.
Genre, Headphones and Speakers are starting points to adjust; Headphones and
Speakers are not calibrated for any equipment.

| Preset | Category | 32 | 64 | 125 | 250 | 500 | 1k | 2k | 4k | 8k | 16k | Headroom | Spatial |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Neutral / Flat | neutral | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | +0.0 dB | — |
| Pop | genre | -1 | 0 | +1 | +2 | +3 | +2 | +1 | +1 | +2 | +2 | -4.3 dB | — |
| Rock | genre | +4 | +3 | +2 | 0 | -1 | -1 | +1 | +2 | +3 | +3 | -5.1 dB | — |
| Jazz | genre | +2 | +2 | +1 | +1 | -1 | -1 | 0 | +1 | +2 | +2 | -3.1 dB | — |
| Classical | genre | +3 | +2 | +1 | 0 | 0 | 0 | -1 | -1 | +1 | +2 | -3.9 dB | — |
| Hip-Hop | genre | +5 | +4 | +2 | +1 | -1 | -1 | 0 | +1 | +1 | +2 | -6.4 dB | — |
| Electronic / Dance | genre | +4 | +4 | +1 | 0 | -1 | 0 | +1 | +2 | +3 | +3 | -5.4 dB | — |
| Folk / Acoustic | genre | -1 | 0 | +1 | +2 | +1 | +1 | +2 | +2 | +1 | 0 | -3.1 dB | — |
| R&B | genre | +3 | +5 | +3 | +1 | -1 | -1 | +1 | +1 | +2 | +2 | -6.7 dB | — |
| Metal | genre | +4 | +3 | 0 | -1 | -2 | 0 | +2 | +3 | +3 | +2 | -5.1 dB | — |
| Bass Boost | tone | +6 | +5 | +3 | +1 | 0 | 0 | 0 | 0 | 0 | 0 | -7.6 dB | — |
| Treble Boost | tone | 0 | 0 | 0 | 0 | 0 | 0 | +1 | +3 | +5 | +6 | -6.9 dB | — |
| Vocal | tone | -2 | -2 | -1 | 0 | +2 | +3 | +3 | +2 | 0 | -1 | -4.5 dB | — |
| Podcast / Speech | tone | -6 | -4 | -2 | 0 | +2 | +3 | +3 | +2 | 0 | -2 | -4.5 dB | — |
| Headphones | space | +2 | +1 | 0 | 0 | 0 | 0 | -1 | 0 | +1 | +1 | -2.7 dB | — |
| Speakers | space | +3 | +2 | +1 | 0 | 0 | 0 | 0 | 0 | +1 | +1 | -3.9 dB | — |
| Acoustic / Live | space | +1 | +1 | 0 | 0 | 0 | +1 | +1 | +2 | +1 | 0 | -2.9 dB | — |
| Hall | space | +1 | +1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | -1 | -1.7 dB | room 0.85, decay 0.6, mix 0.35 |
| Room | space | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | +0.0 dB | room 0.3, decay 0.35, mix 0.2 |
| Loudness (earlier EQ) | personal | +3 | +4 | +1 | 0 | 0 | 0 | 0 | +1 | +3 | +2 | -5.3 dB | — |
## Platform capability matrix

Sources: strings and compiled-file list of the Android `libmpv.so` in our
APK (only `af_biquads.c`, i.e. `equalizer`, and `vf_overlay.c` from
libavfilter; no `volume`, `alimiter`, `aecho` or `dynaudnorm`; no mpv
`volume-gain`). Linux uses the system FFmpeg 7 (`ffmpeg -filters`).

| Platform | EQ + preamp/headroom | Spatial (Hall, Room) | Limiter | Normalization | Status |
|---|---|---|---|---|---|
| Android phones/tablets | yes | **no** (no echo filter) | no | no | filters verified in the APK; not run on a device |
| Android TV | same as Android | no | no | no | same build; not run on a TV |
| iOS / iPadOS | expected | off (unverified) | off | expected | engine build not inspected; not run |
| macOS | expected | off (unverified) | off | expected | not inspected; not run |
| Windows | expected | off (unverified) | off | expected | not inspected; not run (Windows builds not for distribution) |
| Linux | yes | yes | yes | yes | **measured** (see below) |
| Web / browser demo | no | no | no | no | browser playback has no filter chain |
| Samsung Tizen | — | — | — | — | not built. A web client could use the Web Audio API (BiquadFilter/Convolver); not designed yet |
| LG webOS | — | — | — | — | not built; same as Tizen |

Where a feature is missing, the control is disabled with an explanation and
music plays normally. Hall and Room are shown as "not available", not
replaced with an EQ curve.

**Sources and routes.** Processing applies to everything the engine
decodes: local files, hub streams, Subsonic streams and offline copies.
Changes made outside the app come after RetroWheel's output and are out of
its control: system EQ, Dolby/vendor effects, Bluetooth codecs, TV sound
modes, AirPlay/Chromecast receivers. RetroWheel plays no DRM-protected
content.

**Linked devices (Link & Play).** The preset runs on the device that
produces the sound. The controller sends `sound_preset` or `sound_bypass`
(owners only; guests cannot change the sound). The receiver applies it with
*its own* capabilities and reports back its preset, bypass, headroom,
capabilities and the presets it supports. The controller shows only what
the receiver confirmed. Nothing is processed on the controller and nothing
is processed twice.

**CPU.** Measured with `ffmpeg -benchmark` on a 2.3 GHz Xeon (one core),
10 minutes of 48 kHz stereo audio:

| Chain | CPU time |
|---|---|
| pass-through | 0.77 s |
| EQ (11 bands) | 3.38 s (+0.44 % of one core) |
| EQ + echo + limiter | 4.56 s (+0.63 % of one core) |

Not measured on phones; ARM cores will be slower but the cost should stay
small. Latency: biquads add no buffering; `alimiter` adds about 5 ms of
lookahead (Linux only).

## Tests run (28 Nov 2026)

Automated, `test/presets_test.dart`:
- all 19 factory presets exist with values in range; headroom keeps every curve ≤ 0 dB;
- **FFmpeg measurement**: Flat changes the signal by less than 0.02 dB.
  Rock, Podcast/Speech and Treble Boost were measured at 7 frequencies;
  every reading is within 0.01 dB of the model (test limit 0.3 dB);
- clipping: a bass-heavy signal at −1.7 dBFS goes to +4.43 dBFS with Bass
  Boost without headroom, and −3.12 dBFS with it;
- Hall's echo is accepted by FFmpeg and does not raise the peak level;
  stereo is processed the same as mono; 22.05/32/44.1 kHz chains are
  accepted;
- controller: no stacking, edits as personal copies, save/duplicate/rename/delete,
  reset and Flat, bypass and level-matched bypass, persistence, migration
  from the old EQ setting, strict import (format, version, band count,
  frequencies, ranges, NaN, size), per-output only with a real output name;
- engine: preset switches and bypass send live commands without a rebuild;
  spatial rebuilds once; the song is never reopened; a low-sample-rate file
  drops the bands it cannot hold;
- regression: saved audio settings now apply on the first song (before,
  they applied only after the Audio menu was visited);
- Link & Play: the receiver applies or refuses (Hall on Android) and
  reports its confirmed state; guests are refused;
- UI: Music Presets sits directly above Music Brain; wheel editing of a
  band shows real units and range; compare/bypass.

Real engine (libmpv on Linux, `integration_test/formats_test.dart`):
- output captured from the engine (`ao=pcm`), Bass Boost and Treble Boost at
  64 Hz/1 kHz/8 kHz: within 0.1 dB of the model;
- live switch mid-song (recorded from the real-time PulseAudio output):
  −7.58 dB measured vs −7.53 dB model, applied by `af-command` without a
  rebuild; no peak spike at the switch (click check);
- rapid preset changes, 20 band edits and bypass toggles while playing:
  no error and playback continued; Hall rebuilds the chain and playback continues.

**Not tested:** any phone, tablet or TV; iOS/macOS/Windows engines;
Bluetooth or other output-route changes; background playback with presets;
long-term battery use; listening tests. No listening comparison was done
here, and the measurements say nothing about which preset sounds better to
a person. No claim is made that presets sound the same on different devices.
