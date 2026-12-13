# Firebase Analytics and Crashlytics

## Intent

The blueprint ships PostHog (analytics) and Sentry (crash and error reporting). Add Firebase Analytics and Crashlytics as two more optional features, so an app made from the blueprint can run on Firebase alone: one console, one vendor, and no extra keys in the env files (both read the per-flavor `google-services.json` / `GoogleService-Info.plist` that already exist). PostHog and Sentry stay available for apps that want them.

## Goals

- Two new init features, on by default: Firebase Analytics (`--no-firebase-analytics`) and Crashlytics (`--no-crashlytics`). An all-Firebase app is `--no-posthog --no-sentry`.
- Each of the four features can be kept or removed independently. When both analytics vendors are kept, every event and screen goes to both. When both crash vendors are kept, every Dart crash and every `AppLogger.error` goes to both, and native crashes go to Crashlytics only (see Crashlytics below).
- The blueprint repo itself runs with all four on.
- Firebase Analytics: events, screen views and `reset()` through the existing `AnalyticsRepository` contract. Anonymous: no UID, no PII, **no advertising ID** (IDFA / GAID) collected by Firebase Analytics.
- Crashlytics: Flutter framework errors, uncaught async errors and native crashes as fatal, including Android NDK crashes (C/C++, the Flutter engine's `libflutter.so`). Every `AppLogger.error` with an error object goes as non-fatal. No user identifier.
- Readable stack traces for release builds: Dart symbols for obfuscated builds and native symbols reach Crashlytics (dSYM on iOS; R8 mapping and NDK symbols on Android).
- An init combination "Firebase only" runs in CI.

## Non-goals

- Firebase Performance Monitoring (the counterpart of Sentry tracing / `sentryTracesSampleRate`).
- Linking the ads consent (UMP, `AdsConsentController`) to Analytics consent mode. Worth doing later for apps that serve ads in the EEA.
- Changing the default of any existing feature or the meaning of any existing flag.
- Tracking tab switches inside the shell route that today's `PosthogObserver` does not see either.

## Anti-goals

- A generated app that removed a vendor but still compiles, imports or ships its SDK, or fails `make analyze`, `make check-test-layout` or the coverage gate.
- Firebase Analytics collecting the advertising ID, or an app scaffolded with `--no-ads` declaring the Android `AD_ID` permission because of Firebase Analytics.
- Analytics or crash reporting ever crashing the app or failing a user action.
- Dart-side events or crashes sent from staging debug runs (same intent as PostHog's `optOut` today). Our call, accepted gap: the native Analytics SDK logs its automatic launch events (`first_open`, `session_start`) before Dart can turn collection off. Staging has its own Firebase project, so production data stays clean. Closing the gap would need per-flavor native defaults (including the markerless pbxproj), so it is not done; `docs/setup.md` says so in one line.
- Breaking existing scaffold commands: `--yes` with no flags still produces a working app.

## Constraints

- Firebase SDK imports stay in `data/` layers and entrypoints (AGENTS.md 1.2). Exceptions must be named in AGENTS.md and `docs/tech.md` in the same change.
- Init strips code with `BEGIN_<NAME>` / `END_<NAME>` markers and whole paths (`FeatureRule` in `tool/src/manifest.dart`). New marker names go in `featureRules`. `project.pbxproj` cannot hold markers: an Xcode build phase that belongs to a feature is removed by init by its fixed object ID (precedent: the AdMob "Set AdMob App ID" phase).
- Test layout mirrors `lib/`. Every test file must compile and keep at least one test under any combination of removed features.
- `analyticsRepositoryProvider` today lives in `posthog_analytics_repository.dart` and exposes the concrete PostHog type; `test/app_test.dart`, `integration_test/helpers/emulator_harness.dart` and `firebase_auth_repository.dart` depend on that.
- Riverpod code-gen only; `make codegen` after changing annotated code.
- Conventional commits; the blueprint version is bumped by release-please, never by hand. This is a `feat`, not breaking.

## Approaches

- **1. One file per vendor plus a fan-out repository (picked).** `PostHogAnalyticsRepository` and a new `FirebaseAnalyticsRepository` each live in their own file; a new `AppAnalyticsRepository` (always present) holds the list of active vendors and forwards each call to all. Init deletes a removed vendor's file and test by path. Each SDK stays isolated with its own tests, and a third vendor is easy later. Cost: more files, and the mocked provider type changes in the tests, the harness and auth.
- **2. One class with a marker block per vendor in every method** (today's pattern, renamed). Fewer files, but one file imports two SDKs, error handling repeats per vendor per method, and the test file is marker-heavy.
- Crash reporting has no abstraction today (Sentry is wired in `main.dart`, `initLogging` and the router). Crashlytics follows the same shape in both approaches: marker blocks, no new interface, since nothing calls crash reporting through one.

The user picked 1.

## Design

### Init (`tool/`)

- `Feature.firebaseAnalytics` (CLI `firebase-analytics`) and `Feature.crashlytics`, with labels in `tool/init.dart` (usage text and interactive prompt), default on.
- `featureRules`:
  - `posthog`: marker `POSTHOG` plus paths `lib/core/data/posthog_analytics_repository.dart` and its test.
  - `firebaseAnalytics`: marker `FIREBASE_ANALYTICS` plus paths `lib/core/data/firebase_analytics_repository.dart` and its test.
  - `crashlytics`: marker `CRASHLYTICS`, plus removal of the Crashlytics Xcode build phase by ID.
  - `sentry`: unchanged.
- Tests in `test/tool/` updated for the new features.
- CI matrix (`.github/workflows/blueprint.yml`): the all-off combination also passes `--no-firebase-analytics --no-crashlytics`; add a Firebase-only combination `--no-posthog --no-sentry`.

### Analytics

- `lib/core/data/app_analytics_repository.dart` (always kept): `AppAnalyticsRepository implements AnalyticsRepository`, built from a list of `AnalyticsRepository`. Each call goes to every vendor; one vendor failing never stops the others or reaches the caller. Empty list = no-op. It holds `analyticsRepositoryProvider` (`keepAlive`, exposes `AppAnalyticsRepository`), whose list entries sit in `POSTHOG` / `FIREBASE_ANALYTICS` markers. This file imports no SDK.
- `posthog_analytics_repository.dart`: same behavior as today. Its internal `POSTHOG` markers and its provider go away (the whole file is deleted when PostHog is off).
- `firebase_analytics_repository.dart` (new):
  - `captureEvent` → `logEvent`. Parameter values: `String` and `num` pass through, `bool` becomes `'true'` / `'false'`, anything else its `toString()`.
  - Event names that Firebase rejects (not 1-40 chars of letters, digits, `_` starting with a letter, or a reserved prefix such as `firebase_`, `google_`, `ga_`) are dropped with an `AppLogger.warning`, never thrown.
  - `captureScreen` → `logScreenView`; `reset` → `resetAnalyticsData`.
  - Errors swallowed and logged with `AppLogger.error`, like the PostHog class.
- Screen tracking: replace `PosthogObserver` in `core/router/app_router.dart` with one backend-agnostic observer in `core/router/` that calls `analyticsRepositoryProvider.captureScreen(name)`. Screen names stay what `PosthogObserver` sends today. The router then imports no analytics SDK, and the `posthog_flutter` channel mock in `test/flutter_test_config.dart` goes away if nothing else needs it.
- Callers switch to the new provider type: `firebase_auth_repository.dart`, `test/app_test.dart`, the integration harness.
- `main.dart`, `FIREBASE_ANALYTICS` block after `Firebase.initializeApp`: `setAnalyticsCollectionEnabled(false)` when `verboseSdks` (staging debug), true otherwise.
- No advertising ID:
  - Android: `google_analytics_adid_collection_enabled` = false in the manifest, inside `FIREBASE_ANALYTICS` markers.
  - iOS: the Firebase Analytics variant without ad-ID support (`$FirebaseAnalyticsWithoutAdIdSupport = true` in the Podfile, inside markers).
  - With `--no-ads`, the generated Android app must not declare `AD_ID` because of Firebase Analytics.

### Crashlytics

- `main.dart`, `CRASHLYTICS` block right after `Firebase.initializeApp`:
  - `setCrashlyticsCollectionEnabled(!kDebugMode)`.
  - `FlutterError.onError` → fatal record.
  - `PlatformDispatcher.instance.onError` → fatal record.
- `initLogging` (`lib/core/utils/app_logger.dart`), `CRASHLYTICS` block next to the Sentry one: SEVERE records with an error → `recordError(fatal: false)`, with the logger name and message as the reason. `initLogging` runs before Firebase is initialized, so forwarding must be a no-op (not a throw) until it is.
- When Sentry is kept too:
  - Dart crashes and forwarded errors reach both. `SentryFlutter.init` runs later and installs its own `FlutterError.onError` and zone; the result must be that neither vendor's handler replaces the other's.
  - Native crashes belong to Crashlytics (user's decision). `SentryFlutter.init` sets `enableNativeCrashHandling = false` only when Crashlytics is also kept. That line sits in a `CRASHLYTICS` block inside the `SENTRY` block: removing either feature leaves the right code. The builder confirms nested markers strip correctly (`tool/src/markers.dart`) or picks another construction with the same result.
  - An app that keeps Sentry and removes Crashlytics behaves exactly as today.
- Native setup, inside `CRASHLYTICS` markers:
  - Android: the `com.google.firebase.crashlytics` Gradle plugin (settings + app), plus `firebase-crashlytics-ndk` with native symbol upload enabled for release builds.
  - iOS: the Crashlytics dSYM upload run script for both flavors (it can reuse the flavor detection of "Copy GoogleService-Info.plist"), removed by init by ID.
- Symbols:
  - Dart: release builds built with `--split-debug-info` upload their symbol folder (`firebase crashlytics:symbols:upload`).
  - Android NDK: upload native symbols for release builds.
  - Wire both into the release flow and `docs/release_guide.md`. `build-prod-ipa` stays unobfuscated as today.

### Docs and rules

- AGENTS.md 1.2 and `docs/tech.md`: name where `firebase_analytics` and `firebase_crashlytics` may be imported. Also fix the existing rule that omits `core/utils/app_logger.dart` as an allowed place for `sentry_flutter`.
- AGENTS.md keepAlive list: the analytics provider now exposes `AppAnalyticsRepository`.
- Update:
  - `README.md` (feature flag table and feature list).
  - `docs/setup.md` (enabling Analytics and Crashlytics in each Firebase project; no env keys).
  - `docs/release_guide.md` (symbol upload, checking DebugView and the Crashlytics dashboard, store privacy declarations for crash data and app interactions, no advertising ID from Analytics).
  - `docs/testing_guide.md` (how to mock the analytics provider).
  - `docs/next_steps.md` if it names the vendors.

## Left to the builder

- Package versions of `firebase_analytics` and `firebase_crashlytics` compatible with the pinned `firebase_core`; the Crashlytics Gradle plugin version.
- How to mock the Firebase SDKs in the repository tests (mocktail on the SDK class in `data/` tests is fine; controller tests keep mocking the repository).
- The observer's name, and how it gets the screen name from GoRouter.
- How the symbol upload is wired: a new make target or part of `build-prod-*`; where the Firebase app IDs it needs come from.
- How the `--no-ads` / Firebase Analytics `AD_ID` rule is met (for example `tools:node="remove"` in markers).
- Whether to set an `environment` default event parameter or custom key. Each flavor already has its own Firebase project, so it is optional.
