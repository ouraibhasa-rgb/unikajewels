# Trademark and unsupported-claim review

Reviewed 28 Nov 2026: app UI strings, README, PRIVACY, store drafts,
website drafts. Automated guard: `test/discovery_test.dart` fails if the
banned phrases below appear in store or website copy.

## Third-party names

| Name | Where it may appear | Rule |
|---|---|---|
| iPod / Apple | internal docs; website footer trademark notice | Not in app name, icon, subtitle, keywords, screenshots or ads. No device outlines (the logo pack prompt excluded them). |
| Winamp | help page and in-app compatibility text describing the `.wsz` format, with a non-affiliation note | Not in titles, subtitles, keywords or menu names. The in-app menu was renamed from "Winamp Skins" to "Classic Skins (.wsz)". |
| VLC | internal benchmark docs; comparison framework with sources | Not in public marketing copy or keywords. |
| Spotify, Plex, Poweramp, Musicolet, Webamp | comparison framework only, sourced and dated | Not in store metadata. |

The logo pack is original artwork (no Apple logo, iPod outline, Winamp
lightning bolt or VLC cone, per its generation notes). The name RetroWheel
and the artwork have **not** been legally cleared (see docs/NAMING.md).

## Claims removed or corrected

| Before | After | Where |
|---|---|---|
| "plays virtually every format" | tested-format list plus "depends on device" | README, engine comment |
| "The Android release build has no INTERNET permission" (false) | "Network is used only for features you turn on" | README |
| "Winamp Skins" menu | "Classic Skins (.wsz)" + non-affiliation note | app |
| Ad-free/no-tracking language around Music Brain providers | external AI removed entirely | app, docs |

## Banned in public copy (unless evidence is added)

"best", "#1", "number one", "leading", "trending", "most secure",
"military-grade", "plays everything", "every format", "any format",
"works on every platform", "all devices", "universal player", "audited",
"end-to-end encrypted", "hearing protection", "studio-accurate",
"calibrated" (except "not calibrated"), ratings/reviews/download counts.

## Qualified wording allowed (backed by implementation)

- "No ads, no account, no in-app purchases" — no ad or billing SDKs; verified in dependencies.
- "Works offline" — local playback has no network dependency (tests run without network).
- "Privacy-focused" — only together with the concrete list on privacy.html.
- "Signed requests between your devices" — Ed25519, tested in hub_test.
