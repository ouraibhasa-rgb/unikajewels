# Name research (shortlist only — no name chosen)

Searched 28 November 2026 with a general web search (US results), which
covers app-store listing pages that are indexed. **Not checked:** trademark
registers (USPTO, EUIPO, WIPO Global Brand Database, India IP), domain
availability, Google Play search, regional App Stores. These must be
checked, ideally by a trademark professional, before a name is used.

| Candidate | Exact-name hits found | Nearby names | Risk | Notes |
|---|---|---|---|---|
| PocketRefrain | none | "Refrain" (Discord presence tool for Apple Music on Linux) | low | Distinct compound; describes a pocket player. |
| LoopKeeps | none | several "Loop" social/timer apps | low–medium | "Loop" is crowded but not in music players found. |
| ReelNest | none | Reelhub, Reelster, ReelGuide (video/movie apps) | medium | "Reel" suggests video/movies more than music. |
| RewindHarbor | none | "Rewind: Music Time Travel" (music app), Rewind.ai | medium | A music app already uses "Rewind". |
| DialMuse | none | **MuseDial** — an iOS music player built around a dial | **high** | Same words reversed, same product category. Not recommended. |
| ClickCadence | none | **Cadence – music player** (Subsonic client for Mac) | **high** | Same category, overlaps Subsonic feature. Not recommended. |

Avoided by design: any Apple/iPod or Winamp-derived mark ("Pod",
"Classic", "Amp", "Llama").

**Suggested shortlist for formal checks:** PocketRefrain, LoopKeeps,
ReelNest (in that order).

## Changing the name safely

- Display name: `--dart-define=RW_APP_NAME=PocketRefrain` (lib/core/branding.dart).
- Launcher label: `android:label` in AndroidManifest.xml and
  `CFBundleDisplayName` in ios/Runner/Info.plist.
- **Do not change** the Android `applicationId` (`com.unika.retrowheel`),
  the iOS bundle identifier, signing keys, keychain groups or storage keys:
  changing them makes stores treat it as a new app and existing users lose
  their library, playlists and device pairings.

Sources: web search results for each candidate, including
[MuseDial on Product Hunt](https://www.producthunt.com/posts/musedial),
[Cadence – music player](https://apps.apple.com/app/id6748622506),
[Rewind: Music Time Travel](https://apps.apple.com/app/id6444778869),
[Refrain on PyPI](https://pypi.org/project/refrain).
