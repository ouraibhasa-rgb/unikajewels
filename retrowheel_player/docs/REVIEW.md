# Devil's-advocate feature review

Verdicts: keep / simplify / defer / reject. Nothing requested was removed
silently; deferred items are listed with the reason.

| Feature | Benefit | Main risks | Verdict |
|---|---|---|---|
| Classic wheel UI + accessible alternatives | Identity of the app; all actions also by touch rows, keyboard, remote, screen reader | Wheel gestures are hard for some users | keep |
| Local playback (libmpv) | Broad format support offline | LGPL obligations; Windows licence unverified; app size | keep — Windows build not for distribution until licence verified |
| Library Health & recovery | Clear answers when files vanish | Probing large libraries is slow | keep (runs on demand) |
| Sample music + Welcome | First-run success without permissions | Users confusing samples with their music | keep — removable in Settings |
| Playlists with CRDT sync | Offline edits merge safely | Complexity | keep |
| Recommendations & mixes | Rediscovery, explanations, all local | Weak with sparse history; synthetic backtests prove little | keep — explanations admit low confidence |
| Background mix refresh | Fresh mixes | OS background limits | simplify — refresh while open; missed runs collapse |
| Music Brain (local rules) | Natural shortcuts | Users may expect a chatbot | keep — labelled "works offline", narrow tool set |
| External AI (ChatGPT/Claude) | — | Keys, cost, privacy | **removed** per instruction |
| Personal Music Hub | Phones are not servers; one place to serve music | Users must run a computer/NAS; LAN cleartext | keep — signed requests; recommend a private network |
| Link & Play | TV plays, phone controls | Two-device bugs untested on hardware | keep — opt-in, explicit protocol, documented limits |
| Multi-room synchronized audio | — | Clock sync, latency, very hard to get right | **defer** — clearly labelled unavailable |
| Custom VPN / relay | — | Security, hosting cost | **reject** custom VPN; **defer** relay (costs in docs/BACKEND.md) |
| TV: Android TV | Same app | UI quality review by Google | keep — untested on hardware |
| TV: Tizen / webOS | Reach | No media_kit; background audio limits; certificates | **defer** — research only (docs/TV.md) |
| Winamp classic skins | Nostalgia | Untrusted archives; IP of skin authors | simplify — colours only, strict validation, user-owned skins |
| Winamp modern skins (.wal) | — | Requires scripts | **reject** (never run scripts) |
| Backgrounds (image/GIF/colour) | Personal look | Readability, memory | keep — text protection, size limits, still GIFs on reduced motion |
| Video backgrounds | — | Competes with the media engine, battery | **defer** |
| Music Presets (EQ) | Common request; tone control | Unequal engine builds; loudness/clipping | keep — automatic headroom, honest per-platform availability |
| Hall/Room spatial | Requested | Needs echo filter missing on Android | simplify — Linux only; unavailable elsewhere, never faked with EQ |
| Per-output presets | Requested | Output not reliably identified by the engine | simplify — explicit choice offered only where a real output name exists |
| Glass appearance | Modern look | Contrast, GPU cost | keep — contrast-safe, auto off for high contrast/low power |
| Free, no ads, no purchases | Trust | No revenue to fund hosting | keep — no hosted services required |
