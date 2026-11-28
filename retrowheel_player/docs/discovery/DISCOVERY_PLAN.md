# Discovery measurement and experiment plan

Goal: make the app's benefits clear and its claims verifiable. No promise
of rankings or recommendations. Discovery metrics are kept separate from
product-quality metrics; a higher ranking does not mean better reliability.

## 0. Baseline (before any metadata change)

Record for 2–4 weeks after the first store release, by country and date:
store impressions, product-page views, page-view→install conversion,
category rank (if shown), search terms that lead to installs (Play
Console "search terms" acquisition report; App Store Connect "App Store
Search" source), website visits and referrers (only if a privacy-respecting
web analytics tool is approved), support themes.

## 1. Product-quality metrics (separate dashboard)

Only from store-provided, aggregate, consent-respecting data (Play
Console Android vitals, App Store Connect crashes; the app itself has no
analytics): crash-free users, ANRs, store review themes. In-app funnel
events (first successful playback, import completed, pairing completed)
would need an opt-in analytics feature, which **does not exist and is not
planned without explicit approval**. Until then, estimate these with
beta testers who agree to share results.

## 2. Prioritized experiments (one variable at a time)

| # | Hypothesis | Change | Primary metric | Tool | Minimum |
|---|---|---|---|---|---|
| 1 | Showing the click wheel first increases page→install conversion | Screenshot order: wheel first vs library first | conversion | Play store listing experiment; App Store product page optimization | run ≥ 7 days and until the tool reports enough data; no early stopping |
| 2 | Leading with "your own music, offline" beats leading with nostalgia | Short description / subtitle wording | conversion | same | as above |
| 3 | A TV screenshot helps Android TV discovery | add TV screenshot set | TV installs | Play Console | after TV hardware testing passes |
| 4 | Help pages answer real questions | publish the five Q&A pages | organic visits to those pages; support tickets on those topics | site logs | 4 weeks |

Don't change icon, title and screenshots at the same time. Write the
hypothesis and the primary metric down **before** starting each test.

## 3. AI-assistant visibility (limited observational sample)

There is no single AI recommendation algorithm. Run this fixed question
set monthly, in a clean session, and record: service, model/version if
shown, date, region, whether RetroWheel appears, sources it cites, and
factual errors.

1. "Free offline music player for Android with no ads"
2. "Music player app with a click wheel"
3. "App that can use classic .wsz skins on my phone"
4. "Control music playing on my TV from my phone without a subscription"
5. "Private music player that makes playlists from my listening history on device"
6. "Music player with EQ presets and no ads for iPhone" (only after iOS release)

Report as "appeared in N of M answers on <date>", never as a ranking.
Improve by fixing factual errors at the source (website, store listing,
docs), never with hidden text, crawler-only content, fake reviews or
synthetic conversations.

## 4. Things never to do

Buying installs or reviews, incentivized ratings, repeated review prompts,
keyword stuffing, competitor names in metadata, fake comparison sites,
invisible text, fabricated ratings in structured data.
