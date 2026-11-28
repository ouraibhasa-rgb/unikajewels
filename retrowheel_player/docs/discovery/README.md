# Discovery, positioning and trust

| Deliverable | File | State |
|---|---|---|
| Positioning statement and audiences | POSITIONING.md | draft for owner review |
| Verified fact sheet (source of truth) | facts.json → FACT_SHEET.md | done; owner must fill developer and support contact |
| Store metadata (App Store, Google Play) | STORE_LISTINGS.md | draft; lengths checked; **not submitted** |
| Website and help pages | website/ | draft; `noindex` and `robots.txt` block crawling; **not published**, no domain registered |
| Structured data | website/index.html (SoftwareApplication JSON-LD) | draft; no ratings, so not eligible for Google's software rich result |
| Screenshot and demo plan | SCREENSHOTS_AND_DEMOS.md; website/assets/shot-*.png | draft captures from test builds; store captures need real devices |
| Trademark and claim review | CLAIMS_REVIEW.md | done for current copy |
| Security and compatibility evidence | SECURITY_EVIDENCE.md; ../../SECURITY.md | checklist done; security contact missing |
| Comparison framework | COMPARISON.md | sourced, dated; re-verify before use |
| Discovery experiment plan | DISCOVERY_PLAN.md | plan; starts after first store release |

## Completed in the code base

- In-app wording: "Classic Skins (.wsz)" with a non-affiliation note.
- Overstated claims removed from README and engine comments.
- Web app manifest and meta description match the positioning.
- Automated consistency check: `test/discovery_test.dart`.

## External actions that need the owner (not done)

Register a domain and hosting; publish the website and remove `noindex`;
choose the final name after trademark checks; provide the developer name,
support and security contacts; create store accounts and submit listings;
capture device screenshots; arrange professional translation for any
additional launch market; approve (or not) any privacy-respecting
website analytics.
