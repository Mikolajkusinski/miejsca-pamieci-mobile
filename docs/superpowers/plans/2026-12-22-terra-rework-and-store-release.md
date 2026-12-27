# Terra rework and store release

**Goal:** the mobile app looks and behaves like the web app (Terra Studio style), works against the current .NET API and is ready for the App Store and Google Play.

**Scope of v1:** Android and iPhone together; map, details, adding places, recording trails, offline places, forum, account. Sign-in with e-mail and password only. The admin panel stays in the web app.

## Rules

- One branch and one PR per stage, branched off `main`; analyze, tests and builds green before each PR.
- Stages 2, 3 and 4 start with mockups (light and dark) in `docs/mockups/`, approved by the product owner before any UI code. Built screens are compared with them in screenshots before the PR.
- No colours outside the Terra palette. New texts in pl, en, de and ru.
- No AI attribution in commits or PRs.

## Decisions (2026-12-22)

- The foundation publishes the app, so both store accounts are organization accounts. The product owner runs the foundation and opens them.
- Account deletion: approved places and trails stay without an author; forum posts, comments and photos are deleted. The deletion screen and the privacy policy must say so. Apple expects shared user content to go with the account, so this is a review risk to keep in mind.
- Google sign-in is left out of v1 (Apple would then require an equivalent private login option).

## Starting point

- 76 tests pass and analyze is clean, but the theme copies the old cyan web look.
- `ApiClient` sends the Cognito access token; the API validates the audience of the ID token, so every signed-in request is rejected.
- Sign-up and password reset promise a link, Cognito sends a code, and there is no screen to enter it.
- Categories show `value` (a generated identifier) as a translation key; the API now returns `name`, `nameEn`, `nameDe`, `nameRu`.
- Photos up to 10 MB are accepted; the API takes 5 MB, and only jpg, png, webp and gif.
- Offline photos are dropped without notice when their upload fails.
- Every trail's route is fetched with a separate request. No clusters, filters or trail search.
- Maps keys on the development machine are placeholders, so tiles are blank.
- Bundle ids and names differ between platforms; Android targets API 35.

## Stage 1: Working foundations

- [x] Send the ID token; never persist it as part of the user object.
- [x] Code screens for sign-up (with resend) and password reset; an unconfirmed sign-in leads to the code screen.
- [x] Password checklist follows the pool policy: 8+ characters, upper, lower, digit; no symbol required.
- [x] Hide Google sign-in while it is out of scope.
- [x] Development configuration with the real pool; region `eu-north-1`.
- [x] Category names in the app language, with Polish as the fallback.
- [x] Moderation fields in the place and trail models, with status and rejection reason shown to the author.
- [x] Photo limit 5 MB, JPEG output, clear message on rejection.
- [x] Offline queue: failed photos are kept and retried without creating the place twice; entries the API rejects stay visible with the reason instead of retrying forever; entries belong to the user who added them.
- [x] Android target API 36; iOS bundle id `pl.memoryplaces.mobile`; name "Miejsca Pamięci" on both.
- [x] Dependency updates that fit the current Flutter version.
- [x] Remove `api_constants`, `custom_exception`, `google_sign_in`, unused translations; new README. Desktop and web platform folders removed.
- [x] Checked against the local API with a real account.

## Stage 2: Terra style and map

- [x] Mockups: welcome, map, filters, search, place sheet, trail sheet.
- [x] Theme tokens, Manrope everywhere, glass islands, 40 px minimum targets.
- [x] Pins, launcher icon and splash screen.
- [x] Terra map styles, clusters, translucent trails, verified and unverified pins, zoom limit.
- [x] Filters; search over places and trails; whole photos in the details sheet.
- [x] Trail routes without one request per trail (the API list now carries the routes: web repository, `feat/path-list-coordinates`).

## Stage 3: Adding and account

- [x] Mockups: add bar, forms, recording, my objects, settings.
- [x] Place anywhere on the map; forms in the web app's sections.
- [x] Trail recording: pause, recovery after the app is closed, recording with the screen off.
- [x] My places and trails with status and rejection reason; edit and resubmit.
- [x] Profile, language, theme, font size, FAQ, contact.

## Stage 4: Forum

- [x] Mockups: place list, place page, thread.
- [x] Threads, replies, likes, editing and deleting own entries, paging, category filter.

## Stage 5: Store requirements (web repository and app)

- [x] App follows the backend's security changes: limits, public nicknames, hidden places, two-step sign-in (web PRs #34-#43).
- [x] API: delete own account (web PR #41). Entries stay, without an author.
- [ ] Account deletion in the app and at a public web address (both stores).
- [ ] Reporting content, blocking users, filtering objectionable text; reports in the admin panel.
- [ ] Privacy policy and terms on the website, reviewed by a lawyer.

## Stage 6: Quality and release

- [ ] Main flows on an iPhone simulator, an Android emulator and a physical iPhone; four languages, both themes, large font, VoiceOver, TalkBack, no network.
- [ ] Sentry, signing, release builds in CI (including iOS).
- [ ] Store texts, screenshots, privacy forms.
- [ ] TestFlight and Google Play testing, fixes, release.

## Owner actions

- [x] Map IDs for Android and iOS (for the Terra map styles).
- [ ] Google Maps API keys (`AIza...`; not the same as map IDs): Android restricted by package `pl.memoryplaces.mobile` and SHA-1, iOS by bundle id `pl.memoryplaces.mobile`.
- [ ] Open Apple Developer and Google Play organization accounts for the foundation, early: verifying an organization takes time.
- [ ] Before stage 6: public API over HTTPS (backend audit phases 4 and 5, VPS).
