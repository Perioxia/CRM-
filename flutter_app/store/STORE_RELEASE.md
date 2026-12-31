# Mobile store release (Phase 6.8 / 7.3)

The app lives in `flutter_app/`, including the Android and iOS projects.

**Listing copy is versioned** under [`store/metadata/`](./metadata/) (Fastlane `en-US` layout, filled by hand — no Fastlane dependency): `android/en-US/` and `ios/en-US/` title/description files, `data_safety.md` (Play Data Safety answers), and `privacy_url.txt`. Edit those files, not the prose below, and keep them in sync with the public policy at `/privacy`.

## Build

Needs Flutter 3.50.4 and JDK 21.

```bash
cd flutter_app
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release
```

The app talks to `https://crm.perioxia.com` unless built with
`--dart-define=API_BASE_URL=...`. Team chat sends that address as the socket
`Origin`, so any other host must be listed in the server's
`CHAT_WS_ALLOWED_ORIGINS`.

Application id / bundle: `com.perioxia.perioxia_crm`. If Play already reserved
`com.perioxia.crm`, change `applicationId` in `android/app/build.gradle.kts` and
`PRODUCT_BUNDLE_IDENTIFIER` in Xcode to match.

Version: `pubspec.yaml` `1.0.0+1` (versionName / versionCode). The launcher icon
is the web app's "P" brand mark.

## App links

Links to `/f`, `/w`, `/c`, `/book`, `/p`, `/privacy` and `/accept-invite` on
`crm.perioxia.com` open in the app once the host proves it belongs to it. Serve
both files over HTTPS, with no redirect and no sign-in:

- `/.well-known/assetlinks.json` (Android):
  `[{"relation":["delegate_permission/common.handle_all_urls"],"target":{"namespace":"android_app","package_name":"com.perioxia.perioxia_crm","sha256_cert_fingerprints":["<Play app signing SHA-256>"]}}]`
- `/.well-known/apple-app-site-association` (iOS, `Content-Type: application/json`):
  `{"applinks":{"details":[{"appIDs":["<TEAMID>.com.perioxia.perioxiaCrm"],"components":[{"/":"/f/*"},{"/":"/w/*"},{"/":"/c/*"},{"/":"/book/*"},{"/":"/p/*"},{"/":"/privacy"},{"/":"/accept-invite/*"}]}]}}`

The website's middleware redirects unknown paths to `/login`, so serve these two
from nginx or exempt `/.well-known/`. The iOS App ID also needs the Associated
Domains capability.

## Signing (Play)

1. Create an upload keystore (do **not** commit it).
2. Copy [`store/key.properties.example`](./key.properties.example) to
   `android/key.properties` (gitignored) and fill in real values.
3. `flutter build appbundle --release` then signs with it. Without that file the
   release build is left unsigned.

## Privacy / data safety

- Permissions expected: see "Permissions" in [`metadata/data_safety.md`](./metadata/data_safety.md). Attachments go through the system file picker.
- Play Console asks for a declaration (with a short video) for the microphone foreground service: it runs only while a call is on.
- Accounts: email + password / email OTP; optional TOTP 2FA.
- Privacy policy URL to paste in Play Console / App Store Connect: `https://crm.perioxia.com/privacy` (public page shipped in 7.3, `frontend/app/privacy/page.jsx`; also in `store/metadata/privacy_url.txt`). Ship the frontend so it is live **before** submitting the listing.
- Data collected: see [`metadata/data_safety.md`](./metadata/data_safety.md). No advertising SDK.
- Account deletion: in the app under Profile, "Delete account". Play also asks for a web address where deletion can be requested; the web app has no such page yet.

## Listing copy (sales field path)

Copy is versioned in [`store/metadata/`](./metadata/) — paste from there:

- **Android title / short / full:** `metadata/android/en-US/{title,short_description,full_description}.txt`
- **iOS name / subtitle / description:** `metadata/ios/en-US/{name,subtitle,description}.txt`
- **Data Safety answers:** `metadata/data_safety.md`

Length limits are guarded by `frontend/lib/storePrivacy.test.cjs` (Android title ≤ 30 / short ≤ 80; iOS name ≤ 30 / subtitle ≤ 30). Keep the copy consistent with the landing/brand honesty tests (6.11 / 6.12).

## App Store (second)

`flutter build ipa` on a Mac. `Info.plist` sets `ITSAppUsesNonExemptEncryption` = false (HTTPS and OS crypto only; confirm with counsel). Age rating 4+.

## Not done yet

No upload keystore, no store screenshots, `en-US` listing only, and nothing has
been submitted. The iOS project has never been built.
