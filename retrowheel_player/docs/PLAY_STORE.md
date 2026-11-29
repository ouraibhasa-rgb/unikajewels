# Putting RetroWheel on Google Play

Status (29 Nov 2026): **not uploaded.** These steps need your Google
account, payment and identity verification, so only you can do them.
Nothing in this repository logs in to Google for you.

Requirements checked on 29 Nov 2026 (re-check, they change):
- New apps must target **Android 16 (API 36)**. RetroWheel targets 36. ✅
- **Personal** developer accounts created after 13 Nov 2023 must run a
  **closed test with at least 12 testers, opted in for 14 continuous days**,
  then apply for production access. Organization accounts (D-U-N-S number)
  are exempt.
- The **first app bundle must be uploaded by hand** in Play Console; the
  automated workflow can only upload later versions.

## 1. One-time setup (you)

1. Create a Google Play developer account (play.google.com/console), pay
   the one-time registration fee and complete identity verification.
2. Create the app: name (see docs/NAMING.md), default language, App, Free.
   The package name is fixed by the first upload: `com.unika.retrowheel`.
3. Create your **upload key** on your own computer and keep two backups:
   ```
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
   Enrol in **Play App Signing** when Play Console asks (Google keeps the
   app-signing key; you keep the upload key).
4. Add GitHub repository secrets (Settings › Secrets and variables › Actions):
   `RW_KEYSTORE_BASE64` (output of `base64 -w0 upload-keystore.jks`),
   `RW_KEYSTORE_PASSWORD`, `RW_KEY_ALIAS` (`upload`), `RW_KEY_PASSWORD`.
5. Let the normal CI build run (push or Actions › RetroWheel › Run workflow)
   and download `RetroWheel.aab` from the run's artifacts — now signed with
   your upload key. Upload it by hand: Testing › **Internal testing** ›
   Create release.

## 2. Store listing and declarations (you, using the drafts)

| Play Console section | Use |
|---|---|
| Main store listing | docs/discovery/STORE_LISTINGS.md (Google Play section) |
| Graphics | store_assets/Google-Play (512 icon, 1024×500 feature graphic); phone/tablet/TV screenshots captured on real devices |
| Privacy policy URL | host PRIVACY.md on a public page first |
| App access | "All functionality is available without special access" + reviewer notes from docs/RELEASE.md §3 |
| Ads | No ads |
| Content rating | IARC questionnaire (no user-to-user interaction; online lyrics may contain explicit text) |
| Target audience | not designed for children |
| Data safety | docs/RELEASE.md §4 (no data collected/shared) |
| Foreground service | Media playback (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`): background music playback started by the user |
| Android TV | optional; needs TV screenshots and a TV review after TV hardware testing |

## 3. Testing tracks

1. **Internal testing** (up to 100 testers you invite by email): install
   from the Play link, run the physical-device checks in docs/TEST_MATRIX.md.
2. **Closed testing** with at least 12 testers for 14 days (personal
   accounts). Fix what they find; ask them to keep the app installed.
3. Apply for **production access** in Play Console (Dashboard).
4. Production with a **staged rollout** (docs/RELEASE.md §5).

## 4. Later uploads (automated, still started by you)

After the first manual upload, also add `PLAY_SERVICE_ACCOUNT_JSON`
(Google Cloud service account JSON; in Play Console › Users and
permissions, invite that account with "Release apps to testing tracks").
Then Actions › **Publish to Google Play (manual)** › Run workflow, choose
the track (`internal` or `alpha` = closed) and status (`draft` lets you
review in Play Console before it goes out). The workflow runs the tests,
builds a signed bundle with a new version code and uploads it. It never
publishes to production.

Sources: [Testing requirements for new personal accounts](https://support.google.com/googleplay/android-developer/answer/14151465),
[Target API level requirements](https://developer.android.com/google/play/requirements/target-sdk),
[upload-google-play action](https://github.com/r0adkll/upload-google-play).
