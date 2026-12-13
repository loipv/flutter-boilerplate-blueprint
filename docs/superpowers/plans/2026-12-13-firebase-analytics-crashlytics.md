# Firebase Analytics and Crashlytics Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add Firebase Analytics and Crashlytics as two optional, default-on init features next to PostHog and Sentry, so an app scaffolded with `--no-posthog --no-sentry` runs on Firebase alone.

**Architecture:** One file per analytics vendor behind a fan-out `AppAnalyticsRepository` that owns `analyticsRepositoryProvider`. A backend-agnostic route observer reports screens through it. Crashlytics is wired like Sentry, as marker blocks in `main.dart` and `initLogging`, plus native Android/iOS setup. Init removes each feature by markers, by paths, or (for the pbxproj and the `--no-ads` AD_ID case) by a dedicated text transform.

**Tech Stack:** Flutter (via `fvm`), Riverpod 3 code-gen, `firebase_analytics`, `firebase_crashlytics`, Crashlytics Gradle plugin + `firebase-crashlytics-ndk`, `mocktail`, the blueprint init tool (`tool/`).

**Spec:** `docs/superpowers/specs/2026-12-13-firebase-analytics-crashlytics-design.md`

## Global Constraints

- New marker names: `FIREBASE_ANALYTICS`, `CRASHLYTICS`. New features: `Feature.firebaseAnalytics` (CLI `--no-firebase-analytics`), `Feature.crashlytics` (CLI `--no-crashlytics`), both default on.
- Firebase Analytics never collects the advertising ID. An app scaffolded with `--no-ads` (and Firebase Analytics kept) does not declare `com.google.android.gms.permission.AD_ID`.
- No UID, no PII, no Crashlytics user identifier.
- Analytics collection is off when `verboseSdks` (staging debug). Crashlytics collection is `!kDebugMode`.
- When Sentry and Crashlytics are both kept, Sentry sets `enableNativeCrashHandling = false`. An app with Sentry and without Crashlytics behaves exactly as today.
- Analytics and crash reporting never throw into the app.
- Firebase SDK imports only in `data/`, entrypoints and the places AGENTS.md names (updated in Task 8).
- Every test file compiles and keeps at least one test under any feature combination. Test names follow Given-When-Then.
- Absolute `package:blueprint_app/` imports, `AppLogger` only, `make codegen` after annotated changes, `dart format` + `make analyze` before each commit.
- Commits are conventional (`feat(...)`, `docs(...)`, `test(...)`). Never edit version lines or `CHANGELOG.md`.

## Review Focus

1. An event name Firebase rejects (empty, over 40 chars, starting with a digit or `_`, containing `-` or a space, or prefixed `firebase_` / `google_` / `ga_`): dropped with a warning, never thrown, and other vendors still get it. Task 2 tests it.
2. Property values that are neither `String` nor `num` (`bool`, `List`, `Map`, `DateTime`): `bool` becomes `'true'`/`'false'`, anything else `toString()`. Task 2 tests it.
3. One vendor throwing: the other vendors still get the call and the caller sees no error. Task 1 tests it.
4. Routes with a null, empty or whitespace name, non-`PageRoute` routes (dialogs, bottom sheets), and `'/'` (sent as `root ('/')`, as `PosthogObserver` does): no event for the first two. Task 3 tests it.
5. `AppLogger.error` called before `Firebase.initializeApp` (for example a Remote Config failure): no throw, no forward. Task 4 tests it.

---

### Task 1: Fan-out analytics repository

**Files:**
- Create: `lib/core/data/app_analytics_repository.dart`, `test/core/data/app_analytics_repository_test.dart`
- Modify: `lib/core/data/posthog_analytics_repository.dart`, `test/core/data/posthog_analytics_repository_test.dart`, `lib/features/auth/data/firebase_auth_repository.dart`, `test/app_test.dart`, `integration_test/helpers/emulator_harness.dart`

**Interfaces:**
- Produces:
  - `class AppAnalyticsRepository implements AnalyticsRepository` with `AppAnalyticsRepository(List<AnalyticsRepository> vendors)` and `@visibleForTesting List<AnalyticsRepository> get vendors`.
  - `@Riverpod(keepAlive: true) AppAnalyticsRepository analyticsRepository(Ref ref)` in `app_analytics_repository.dart` (generated name stays `analyticsRepositoryProvider`).
  - `PostHogAnalyticsRepository([Posthog? posthog])`, defaulting to `Posthog()`. The class no longer has a provider or inner markers.

- [ ] **Step 1: Write the failing tests** in `app_analytics_repository_test.dart`, with `_MockVendor extends Mock implements AnalyticsRepository`:
  - `'Given two vendors, When captureEvent, Then both receive the name and properties'`: verify each `.captureEvent('e', properties: {'k': 'v'})` called once.
  - `'Given two vendors, When captureScreen and reset, Then both receive them'`.
  - `'Given the first vendor throws, When captureEvent, Then the second still receives it and the call completes'`: first `thenThrow(Exception('x'))`; `expectLater(repo.captureEvent('e'), completes)`; second verified once. Same test shape for `captureScreen` and `reset`.
  - `'Given no vendors, When every method is called, Then each completes'`.
  - `'Given the provider, When read, Then it lists the kept vendors'`: `ProviderContainer().read(analyticsRepositoryProvider).vendors`. Inside `// BEGIN_POSTHOG` markers, expect one `isA<PostHogAnalyticsRepository>()`. (Task 2 adds the Firebase line.)
- [ ] **Step 2: Run** `fvm flutter test test/core/data/app_analytics_repository_test.dart`. Expected: FAIL (file missing).
- [ ] **Step 3: Implement** `AppAnalyticsRepository`.
  - Each method awaits every vendor in order, each in its own `try/catch` that logs `_log.error('<method> failed in <runtimeType>', ...)`.
  - Provider: `AppAnalyticsRepository([ /* BEGIN_POSTHOG */ PostHogAnalyticsRepository(), /* END_POSTHOG */ ])`, with markers on their own lines. The vendor import sits inside the same markers. The file imports no SDK.
  - Move the provider out of `posthog_analytics_repository.dart`, drop its inner markers, and make the constructor take an optional `Posthog`. Drop the marker-only parts of its test and keep its `Given/When/Then` cases.
  - `make codegen`.
- [ ] **Step 4: Switch callers** to `AppAnalyticsRepository`:
  - `firebase_auth_repository.dart` imports the new file.
  - `test/app_test.dart`: `_MockAnalyticsRepository implements AppAnalyticsRepository`; remove the comment about the concrete PostHog type.
  - `emulator_harness.dart`: replace `_NoopAnalyticsRepository` with `AppAnalyticsRepository(const [])`.
  - `docs/testing_guide.md`: wherever it shows mocking the analytics provider, use the `AppAnalyticsRepository` type.
- [ ] **Step 5: Run** `fvm flutter test` and `make analyze`. Expected: all pass, no issues.
- [ ] **Step 6: Commit** `feat(analytics): fan out analytics calls through AppAnalyticsRepository`.

### Task 2: Firebase Analytics vendor

**Files:**
- Create: `lib/core/data/firebase_analytics_repository.dart`, `test/core/data/firebase_analytics_repository_test.dart`
- Modify: `pubspec.yaml`, `lib/core/data/app_analytics_repository.dart`, `test/core/data/app_analytics_repository_test.dart`, `lib/main.dart`, `android/app/src/main/AndroidManifest.xml`, `ios/Podfile`

**Interfaces:**
- Consumes: `AppAnalyticsRepository` provider list (Task 1).
- Produces: `class FirebaseAnalyticsRepository implements AnalyticsRepository` with `FirebaseAnalyticsRepository([FirebaseAnalytics? analytics])`. The SDK is resolved lazily (`analytics ?? FirebaseAnalytics.instance`) inside each method's `try`, so constructing it never touches Firebase.

- [ ] **Step 0: Register the feature** so `test/tool/manifest_test.dart` accepts the new marker. Add `Feature.firebaseAnalytics`, `FeatureRule(markers: ['FIREBASE_ANALYTICS'])`, its `_featureLabels` entry (`'Firebase Analytics'`) and its `_usage` line in `tool/init.dart`. Task 7 adds paths, transforms and their tests.
- [ ] **Step 1: Add the dependency.** `fvm flutter pub add firebase_analytics` (a version compatible with the pinned `firebase_core`), then wrap the line in `# BEGIN_FIREBASE_ANALYTICS` / `# END_FIREBASE_ANALYTICS`.
- [ ] **Step 2: Write the failing tests** with `MockFirebaseAnalytics extends Mock implements FirebaseAnalytics`:
  - `'Given a valid name and mixed properties, When captureEvent, Then logEvent gets strings and numbers'`: input `{'s': 'a', 'i': 1, 'd': 1.5, 'b': true, 'l': [1, 2]}`; expect parameters `{'s': 'a', 'i': 1, 'd': 1.5, 'b': 'true', 'l': '[1, 2]'}`.
  - `'Given no properties, When captureEvent, Then logEvent gets null parameters'`.
  - `'Given an invalid name, When captureEvent, Then logEvent is never called'`, one case per name: `''`, `'a' * 41`, `'1abc'`, `'_abc'`, `'has-dash'`, `'has space'`, `'firebase_x'`, `'google_x'`, `'ga_x'`. A 40-char name is accepted.
  - `'Given logEvent throws, When captureEvent, Then it completes'`, and the same for `logScreenView` / `resetAnalyticsData`.
  - `'Given a screen name, When captureScreen, Then logScreenView gets it'`; `'When reset, Then resetAnalyticsData is called'`.
  - `'Given no SDK passed and Firebase not initialized, When captureEvent, Then it completes'`.
  - In `app_analytics_repository_test.dart`, add to the provider test inside `// BEGIN_FIREBASE_ANALYTICS` markers: one `isA<FirebaseAnalyticsRepository>()`.
- [ ] **Step 3: Run** both test files. Expected: FAIL.
- [ ] **Step 4: Implement.**
  - Valid name: `^[A-Za-z][A-Za-z0-9_]{0,39}$` and no reserved prefix (`firebase_`, `google_`, `ga_`). Invalid names → `_log.warning`, return.
  - Errors → `_log.error`.
  - Register `FirebaseAnalyticsRepository()` in the provider list and its import, inside `FIREBASE_ANALYTICS` markers.
  - `make codegen`.
- [ ] **Step 5: Wire the entrypoint and native config**, all inside `FIREBASE_ANALYTICS` markers:
  - `main.dart`, after `Firebase.initializeApp`: `await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(!verboseSdks);`. Update the `verboseSdks` comment (now also used by Firebase Analytics).
  - `AndroidManifest.xml`, inside `<application>`: `<meta-data android:name="google_analytics_adid_collection_enabled" android:value="false"/>`.
  - `ios/Podfile`, top level: `$FirebaseAnalyticsWithoutAdIdSupport = true`.
- [ ] **Step 6: Run** `fvm flutter test`, `make analyze`, `make coverage`. Expected: pass, data ≥ 90%.
- [ ] **Step 7: Commit** `feat(analytics): add Firebase Analytics vendor without advertising ID`.

### Task 3: Backend-agnostic screen tracking

**Files:**
- Create: `lib/core/router/analytics_route_observer.dart`, `test/core/router/analytics_route_observer_test.dart`
- Modify: `lib/core/router/app_router.dart`, `test/core/router/app_router_test.dart`, `test/flutter_test_config.dart`, `docs/testing_guide.md` (lines 72-74)

**Interfaces:**
- Consumes: `analyticsRepositoryProvider` (Task 1).
- Produces: `class AnalyticsRouteObserver extends NavigatorObserver` with `AnalyticsRouteObserver(AnalyticsRepository analytics)`.

- [ ] **Step 1: Write the failing tests** with a mock `AnalyticsRepository` and `MaterialPageRoute`s built with `RouteSettings(name: ...)`, calling the `did*` methods directly:
  - `'Given a named PageRoute, When pushed, Then captureScreen gets its name'`.
  - `'When a route is replaced, Then the new route is captured'`; `'When a route is popped, Then the previous route is captured'`.
  - `'Given the route named /, When pushed, Then the screen is root (\'/\')'`.
  - `'Given a null, empty or whitespace name, When pushed, Then nothing is captured'`.
  - `'Given a non-PageRoute (DialogRoute / RawDialogRoute), When pushed, Then nothing is captured'`.
  - In `app_router_test.dart`:
    - Override `analyticsRepositoryProvider` with a mock in `pumpRouter`.
    - Replace the `PosthogObserver` test (and its import) with `'Given the router, When it is built, Then the root navigator reports screens to analytics'`, which expects one `AnalyticsRouteObserver`.
- [ ] **Step 2: Run** both files. Expected: FAIL.
- [ ] **Step 3: Implement.** Same rules as `PosthogObserver` 6.4.1: only `PageRoute`, name from `settings.name`, `'/'` becomes `root ('/')`. In `app_router.dart`, replace `PosthogObserver()` with `AnalyticsRouteObserver(ref.read(analyticsRepositoryProvider))` (unmarked) and remove the `posthog_flutter` import.
- [ ] **Step 4: Remove the `posthog_flutter` channel mock** from `test/flutter_test_config.dart` and its paragraph in `docs/testing_guide.md`. Run `fvm flutter test`. If any test hits `MissingPluginException`, add the missing override instead of restoring the mock.
- [ ] **Step 5: Run** `fvm flutter test`, `make analyze`, `make coverage`. Expected: pass.
- [ ] **Step 6: Commit** `feat(analytics): track screens through AnalyticsRouteObserver`.

### Task 4: Crashlytics in Dart

**Files:**
- Create: `test/core/utils/app_logger_test.dart`
- Modify: `pubspec.yaml`, `lib/main.dart`, `lib/core/utils/app_logger.dart`

**Interfaces:**
- Produces: in `initLogging`, a `CRASHLYTICS` block that forwards SEVERE records with an error to `FirebaseCrashlytics.instance.recordError(error, stackTrace, reason: '<logger>: <message>', fatal: false)`, only when `Firebase.apps.isNotEmpty`, inside `try/catch` (a failure here must not log at SEVERE again).

- [ ] **Step 0: Register the feature** as in Task 2 Step 0: `Feature.crashlytics`, `FeatureRule(markers: ['CRASHLYTICS'])`, label `'Firebase Crashlytics'`, usage line.
- [ ] **Step 1: Add the dependency.** `fvm flutter pub add firebase_crashlytics`, wrapped in `# BEGIN_CRASHLYTICS` / `# END_CRASHLYTICS`.
- [ ] **Step 2: Write the test** `'Given Firebase is not initialized, When AppLogger.error is called with an error, Then it does not throw'`: `initLogging()`, then `expect(() => const AppLogger('t').error('x', error: Exception('e')), returnsNormally)`. This file has no feature markers, so it survives every combination.
- [ ] **Step 3: Implement** the `initLogging` block next to the Sentry block. Update the doc comments that say "forwarded to Sentry" to name both vendors.
- [ ] **Step 4: Wire `main.dart`** (`CRASHLYTICS` markers, imports inside markers), right after `Firebase.initializeApp`:
  - `setCrashlyticsCollectionEnabled(!kDebugMode)`.
  - `FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError`.
  - `PlatformDispatcher.instance.onError` records `fatal: true` and returns `true`.
  - Inside the `SentryFlutter.init` options, nested inside the `SENTRY` block: a `CRASHLYTICS` marker block (marker lines on their own lines) holding the comment `// Crashlytics owns native crashes when both are kept.` and `options.enableNativeCrashHandling = false;`.
  - Sentry 10.7 chains the handlers set before it (`flutter_error_integration.dart`, `on_error_integration.dart` keep `_defaultOnError`), so Crashlytics' handlers must be set before `SentryFlutter.init`. They are, because `Firebase.initializeApp` comes first.
- [ ] **Step 5: Run** `fvm flutter test test/core/utils/app_logger_test.dart`, then the full suite and `make analyze`. Expected: pass.
- [ ] **Step 6: Commit** `feat(crashlytics): report Flutter, async and logged errors to Crashlytics`.

### Task 5: Crashlytics native setup

**Files:**
- Modify: `android/settings.gradle.kts`, `android/app/build.gradle.kts`, `ios/Runner.xcodeproj/project.pbxproj`

- [ ] **Step 1: Android**, inside `// BEGIN_CRASHLYTICS` markers:
  - `settings.gradle.kts`: `id("com.google.firebase.crashlytics") version "<current 3.x>" apply false`.
  - `app/build.gradle.kts` plugins: `id("com.google.firebase.crashlytics")`.
  - Dependencies: `implementation("com.google.firebase:firebase-crashlytics-ndk")` with the Firebase BoM version `firebase_crashlytics` uses (read it from its `android/build.gradle`).
  - Release build type: `firebaseCrashlytics { nativeSymbolUploadEnabled = true }`.
- [ ] **Step 2: iOS:** add a Run Script phase "Upload Crashlytics Symbols" with the fixed object ID `C4A5B1E02F5C4B7A00C4A5B1`, last in the Runner `buildPhases`.
  - Script: `"${PODS_ROOT}/FirebaseCrashlytics/run"`.
  - Input files: the dSYM paths that Crashlytics documents, plus `$(BUILT_PRODUCTS_DIR)/$(INFOPLIST_PATH)`.
  - It runs after "Copy GoogleService-Info.plist", so the flavor's plist is already in the bundle.
- [ ] **Step 3: Verify the builds:** `make build-staging-apk` and `make build-staging-ios`. Expected: both succeed; the iOS log shows the Crashlytics script ran.
- [ ] **Step 4: Commit** `feat(crashlytics): add Android NDK and iOS dSYM symbol upload`.

### Task 6: Dart symbol upload

**Files:**
- Create: `scripts/crashlytics_app_id.dart`, `test/scripts/crashlytics_app_id_test.dart`
- Modify: `Makefile`

**Interfaces:**
- Produces: `String crashlyticsAppId(String googleServicesJson)`. It returns the sole `client[].client_info.mobilesdk_app_id` and throws `FormatException` on invalid JSON, no client, or more than one client (the message lists the IDs and says to pass `APP_ID=`). `main(args)` prints the ID for the file `args[0]` and exits 64 on error.

- [ ] **Step 1: Write the failing tests**: one client → its ID; two clients → `FormatException` mentioning both IDs and `APP_ID=`; no `client` key → `FormatException`; invalid JSON → `FormatException`.
- [ ] **Step 2: Run** `fvm flutter test test/scripts/crashlytics_app_id_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement**, `dart:` only, like the other `scripts/`.
- [ ] **Step 4: Add Makefile targets** `upload-symbols-staging` / `upload-symbols-prod`, inside `# BEGIN_CRASHLYTICS` markers, with help lines:
  - App ID: `APP_ID` if set, else `dart run scripts/crashlytics_app_id.dart android/app/src/<flavor>/google-services.json`.
  - Then `firebase crashlytics:symbols:upload --app=<id> build/app/outputs/symbols[-staging]`.
  - Then `cd android && ./gradlew app:uploadCrashlyticsSymbolFile<Flavor>Release`.
- [ ] **Step 5: Run** the tests and `make check-test-layout`. Expected: pass.
- [ ] **Step 6: Commit** `feat(crashlytics): add make targets to upload Dart and NDK symbols`.

### Task 7: Init tool and CI

**Files:**
- Modify: `tool/src/options.dart`, `tool/src/manifest.dart`, `tool/src/plan.dart`, `tool/init.dart`, `tool/verify_init.sh`, `.github/workflows/blueprint.yml`, `scaffold.sh` (usage comment)
- Test: `test/tool/options_test.dart`, `test/tool/manifest_test.dart`, `test/tool/plan_test.dart`, `test/tool/markers_test.dart`

**Interfaces:**
- Produces:
  - `Feature.firebaseAnalytics`, `Feature.crashlytics`.
  - `String dropBuildPhase(String text, {required String id, required String name})`, replacing `dropAdmobPhase` (AdMob becomes a call with `_admobPhaseId` / `'Set AdMob App ID'`).
  - `String removeAdIdPermission(String manifest)`: adds `xmlns:tools="http://schemas.android.com/tools"` to `<manifest>` if missing, and `<uses-permission android:name="com.google.android.gms.permission.AD_ID" tools:node="remove"/>` as the first child. Idempotent.

- [ ] **Step 1: Write the failing tests:**
  - options: `cliName` of the new features is `firebase-analytics` / `crashlytics`; `--no-firebase-analytics` and `--no-crashlytics` parse.
  - manifest:
    - `firebaseAnalytics` strips `FIREBASE_ANALYTICS` and removes `lib/core/data/firebase_analytics_repository.dart` and its test.
    - `posthog` also removes `lib/core/data/posthog_analytics_repository.dart` and its test.
    - `crashlytics` strips `CRASHLYTICS` and removes `scripts/crashlytics_app_id.dart` and its test.
  - markers: `'Given a CRASHLYTICS block inside a SENTRY block, When SENTRY is stripped, Then both go'`; `'... When CRASHLYTICS is stripped, Then only the inner block goes'`; `'... When neither is stripped, Then stripMarkerLines keeps both contents'`.
  - plan:
    - `dropBuildPhase` on the committed pbxproj removes only the Crashlytics phase (same shape as the existing AdMob tests), and leaves text unchanged when the phase is absent.
    - `removeAdIdPermission` adds the namespace and the line once, even if called twice.
    - A plan with ads disabled and Firebase Analytics kept rewrites `AndroidManifest.xml` with the removal; a plan with both disabled does not.
- [ ] **Step 2: Run** `fvm flutter test test/tool`. Expected: FAIL.
- [ ] **Step 3: Implement:**
  - Complete the `featureRules` entries from Tasks 2 and 4 with their paths.
  - In `plan.dart`: `dropBuildPhase` for the Crashlytics phase when `crashlytics` is disabled; `removeAdIdPermission` on `android/app/src/main/AndroidManifest.xml` when `ads` is disabled and `firebaseAnalytics` is not.
- [ ] **Step 4: Update `verify_init.sh` and CI:**
  - `verify_init.sh`, mirroring the AdMob checks:
    - With `--no-crashlytics`: no `Upload Crashlytics Symbols` in the pbxproj and no `firebase_crashlytics` in `pubspec.yaml`. Without it: both present.
    - With `--no-firebase-analytics`: no `firebase_analytics` in `pubspec.yaml`.
    - With `--no-ads` and Firebase Analytics kept: the manifest has `AD_ID" tools:node="remove"`.
  - CI matrix: add `--no-firebase-analytics --no-crashlytics` to the all-off line; add `--yes --name blueprint_ci --no-posthog --no-sentry --no-ads`.
- [ ] **Step 5: Run** `fvm flutter test test/tool`, then `tool/verify_init.sh --yes --name blueprint_ci --no-posthog --no-sentry --no-ads`, then `tool/verify_init.sh --yes --name blueprint_ci --no-firebase-analytics --no-crashlytics --no-posthog --no-sentry`. Expected: tests pass, both print `OK`.
- [ ] **Step 6: Commit** `feat(init): add --no-firebase-analytics and --no-crashlytics`.

### Task 8: Docs and rules

**Files:**
- Modify: `AGENTS.md`, `docs/tech.md`, `README.md`, `docs/setup.md`, `docs/release_guide.md`, `docs/next_steps.md`

Per "Writing docs" in AGENTS.md: rules and recipes, no copied values, one home per topic. Feature-specific lines go in `FIREBASE_ANALYTICS` / `CRASHLYTICS` `<!-- -->` markers.

- [ ] **Step 1: `AGENTS.md` 1.2 and `docs/tech.md`:**
  - SDK confinement:
    - `posthog_flutter`: `core/data/` and entrypoints.
    - `sentry_flutter`: `core/utils/app_logger.dart`, `core/router/` and entrypoints. This fixes the existing omission of `app_logger.dart`.
    - `firebase_analytics`: `core/data/` and entrypoints.
    - `firebase_crashlytics`: `core/utils/app_logger.dart` and entrypoints.
  - keepAlive list: `AppAnalyticsRepository` (as `AnalyticsRepository`).
  - Logging line: SEVERE goes to Sentry and/or Crashlytics.
  - `docs/tech.md`: stack and package tables, and the `core/router/` exception (no analytics SDK there anymore).
- [ ] **Step 2: `README.md`:** feature flag table rows and feature list.
- [ ] **Step 3: `docs/setup.md`:**
  - Enable Google Analytics and Crashlytics in each Firebase project; no env keys.
  - One line: staging debug runs still send native launch events (`first_open`, `session_start`) to the staging project.
- [ ] **Step 4: `docs/release_guide.md`:**
  - Run `make upload-symbols-prod` after `make build-prod-aab` (needs the Firebase CLI, logged in).
  - Verify events in DebugView and a test crash in the Crashlytics dashboard.
  - Store privacy declarations: crash logs/diagnostics, app interactions, no advertising ID from Analytics.
  - Checklist line.
- [ ] **Step 5: `docs/next_steps.md`:** name the Firebase vendors where PostHog/Sentry are named, and rewrite "remove PostHog or Sentry after scaffolding" for the new file-per-vendor layout.
- [ ] **Step 6: Run** `make release-preflight`. Expected: pass.
- [ ] **Step 7: Commit** `docs: document Firebase Analytics and Crashlytics`.
