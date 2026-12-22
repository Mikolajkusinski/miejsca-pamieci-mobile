# Miejsca Pamięci – mobile app

Android and iPhone app for [Miejsca Pamięci](https://github.com/Mikolajkusinski/miejsca-pamieci-web), a crowd-sourced map of historical places and trails. Flutter, talking to the .NET API from the web repository; accounts live in AWS Cognito.

What it does today:

- map of places and trails in the web app's colours, with clusters, filters, search and details
- adding, editing and deleting your own places, with up to three photos
- recording a trail with GPS, also with the screen off; an unfinished recording survives closing the app
- own places and trails with the moderators' verdicts, to correct and send again
- saving places without a connection and sending them later (Account → Waiting to be sent)
- account: sign-up and password reset with an e-mail code, light and dark theme, four languages (pl, en, de, ru)

What comes next, the forum included, is in [`docs/superpowers/plans/2026-12-22-terra-rework-and-store-release.md`](docs/superpowers/plans/2026-12-22-terra-rework-and-store-release.md).

## Running it locally

You need Flutter 3.38.4, plus Android Studio for Android and Xcode with CocoaPods for iOS.

1. Start the API from the web repository (`BackendDotNet`, port 5158).
2. Copy `env/dev.json` to `env/local.json` (git-ignored) and fill in the Cognito ids. Use the same pool and app client as the web app: the API accepts tokens from that client only.
3. Add the Google Maps keys (both files are git-ignored):
   - Android: `android/secrets.properties` with `GOOGLE_MAPS_API_KEY=...`
   - iOS: `ios/Flutter/Secrets.xcconfig` with `GOOGLE_MAPS_API_KEY = ...`
4. Run the app:

```console
flutter pub get
flutter run --dart-define-from-file=env/local.json
```

## Configuration

Settings are read at build time from the `env/*.json` file:

| Key | Meaning |
|---|---|
| `API_BASE_URL` | API address. Empty means the local API (`10.0.2.2` on the Android emulator, `localhost` elsewhere). A physical phone needs your computer's address. Production must use `https://`. |
| `PROD` | `true` in store builds. |
| `COGNITO_USER_POOL_ID`, `COGNITO_APP_CLIENT_ID`, `COGNITO_REGION` | Accounts. Without them the app still runs, but only for browsing. |
| `COGNITO_DOMAIN` | Hosted UI domain. Google sign-in is hidden while it is empty, which is the plan for the first release. |
| `SENTRY_DSN` | Crash reports, only when `PROD` is `true`. |

Restrict the Google Maps keys in Google Cloud: Android by package name `pl.memoryplaces.mobile` and signing certificate SHA-1, iOS by bundle id `pl.memoryplaces.mobile`.

## Map

The map colours are in `lib/assets/map_styles/terra_{light,dark}.json`. They follow `docs/google-maps/` in the web repository, but in the older JSON format: the Flutter map can't choose the dark style of a map ID, and a map ID is billed on phones.

Trail routes come with the trail list, so the API must be a version that returns `coordinates` there. With an older one trails are missing from the map.

## Translations

Texts are in `lib/assets/translations/*.json`. After changing them, regenerate both Dart files:

```console
dart run easy_localization:generate -S lib/assets/translations -O lib/translations -o locale_keys.g.dart -f keys
dart run easy_localization:generate -S lib/assets/translations -O lib/translations -o codegen_loader.g.dart
```

Category names come from the API, not from these files.

## Tests

```console
# Static analysis (CI fails on warnings):
flutter analyze --fatal-warnings

# Unit + widget tests:
flutter test

# Happy-path integration test (needs a device or simulator; the backend is
# faked in-process, so no server or Cognito pool is required):
flutter test integration_test/happy_path_test.dart -d <device-id>
```

## Release builds

Android release builds are signed with an upload keystore that lives **outside
the repo** (e.g. `~/keystores/memoryplaces-upload.jks`), referenced from the
git-ignored `android/key.properties`:

```properties
storeFile=/absolute/path/to/memoryplaces-upload.jks
storePassword=...
keyPassword=...
keyAlias=upload
```

Back the keystore and passwords up in a password manager — with Play App
Signing enabled, a lost *upload* key can be reset with Google, but treat it as
production-critical anyway. Without `key.properties`, release builds fall back
to debug signing (installable locally, not publishable).

```console
# Android app bundle for the Play Store:
flutter build appbundle --release --dart-define-from-file=env/prod.json

# iOS (requires the team's signing certificates in Xcode):
flutter build ipa --dart-define-from-file=env/prod.json
```

**Version bumps:** edit `version:` in `pubspec.yaml` — `1.2.3+45` is
versionName `1.2.3` / versionCode `45`. Every store upload needs a higher
`+build` number; bump the semver part for user-visible releases.

**Store submission checklist** (owner actions, once per release cycle):
- Rotate/restrict Google Maps API keys (see "Configuration" above).
- Launcher icons: regenerate with `dart run flutter_launcher_icons` after
  changing the files in `lib/assets/launcher/` (keep them 1024×1024; iOS alpha
  is stripped automatically).
- Screenshots: map light/dark, memory sheet, trail recording.
- Privacy policy URL (coordinate with the web team) — required by both stores.
- Play Data Safety form: location — collected, not shared, app functionality;
  photos — user-provided content; no tracking/ads.
- App Store privacy labels must match `ios/Runner/PrivacyInfo.xcprivacy`
  (precise location + photos, app functionality, no tracking).

## Authors

- Sebastian Mackiewicz
- Mikołaj Kusiński
- Dariusz Karasiewicz
