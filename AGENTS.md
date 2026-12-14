# AGENTS.md

> **System Context**: This file is the "Living Documentation" for this project. It defines the rules, tech stack, and philosophy that must be applied to every request. AI agents (Claude, Codex, Gemini) must read this before writing any code.

---

## 1. Constitution & Core Philosophy

### 1.1 Project Identity

**App:** `blueprint_app` — A Flutter + Firebase starter app
**Stack:** Flutter + Firebase · Feature-First Clean Architecture · Riverpod 3.x code-gen

### 1.2 Architectural Vetos

- **STRICTLY FORBID "Layer-First" architecture** (`lib/controllers/`, `lib/models/`, `lib/views/` (all banned))
- **STRICTLY FORBID** `GetX`, `Provider`, or `Bloc`
- **STRICTLY FORBID Firebase SDK imports** outside of `data/` layers and entrypoints (`main.dart`, `firebase_options_*.dart`). Domain, application, and presentation layers must remain backend-agnostic.
<!-- BEGIN_CRASHLYTICS -->
- The one exception to the Firebase rule above is `core/utils/app_logger.dart`: it imports `firebase_crashlytics` (log forwarding) and `firebase_core` (to skip forwarding until Firebase is initialized).
<!-- END_CRASHLYTICS -->
<!-- BEGIN_POSTHOG -->
- **STRICTLY FORBID `posthog_flutter` imports** outside of `core/data/` and entrypoints.
<!-- END_POSTHOG -->
<!-- BEGIN_SENTRY -->
- **STRICTLY FORBID `sentry_flutter` imports** outside of `core/utils/app_logger.dart` (log forwarding), `core/router/` (observer injection), and entrypoints.
<!-- END_SENTRY -->
<!-- BEGIN_FIREBASE_ANALYTICS -->
- **STRICTLY FORBID `firebase_analytics` imports** outside of `core/data/` and entrypoints.
<!-- END_FIREBASE_ANALYTICS -->
<!-- BEGIN_CRASHLYTICS -->
- **STRICTLY FORBID `firebase_crashlytics` imports** outside of `core/utils/app_logger.dart` (log forwarding) and entrypoints.
<!-- END_CRASHLYTICS -->
<!-- BEGIN_REMOTE_CONFIG -->
- **STRICTLY FORBID `firebase_remote_config` imports** outside of `core/data/` and entrypoints.
<!-- END_REMOTE_CONFIG -->
<!-- BEGIN_ADS -->
- **STRICTLY FORBID `google_mobile_ads` imports** outside of `features/ads/data/`.
<!-- END_ADS -->
- Read config only through `RemoteConfigRepository` / `ConfigKeys` (`ref.watchConfig(key)` or `ref.read(remoteConfigRepositoryProvider).get(key)`); declare new keys in `ConfigKeys`.
- **STRICTLY FORBID leaking raw backend exceptions** (`FirebaseException`, etc.) past the data layer. All exceptions must be mapped to the `Failure` union type.

---

## 2. Core Behavioral Rules

### 2.1 Code Context Discovery (CRITICAL)

**Search the codebase before writing any code or asking clarifying questions.**

1. Use semantic search or grep for existing patterns before creating new ones
2. No assumptions about business logic or implementation details; search first
3. If no results, state this explicitly and request clarification

<!-- BEGIN_BLUEPRINT -->
### 2.1.1 Blueprint Release Context

This repository is the blueprint: a runnable app that `tool/init.dart` renames into a new app. It has two separate versioning concerns:

- The **blueprint version**, with `.release-please-manifest.json` as the source of truth (release-please mirrors it into `BLUEPRINT_VERSION.md` and the README Quick start)
- The **app version** in `pubspec.yaml`

JSON/ARB files cannot hold `BEGIN_<NAME>` / `END_<NAME>` markers, so keys used only by an optional feature use that feature's prefix (`notifications`, `ads`, `apple`, `google`, `anon`); `tool/init.dart` strips them with the feature. See `docs/localization.md`.

For blueprint release work:

1. Read `README.md` and `CHANGELOG.md` first
2. Treat `main` as the default install path for the latest stable blueprint
3. Treat Git tags as reproducible snapshots for older exact blueprint versions
4. Do not edit the version lines or `CHANGELOG.md` by hand, and do not tag by hand: use conventional commit messages and merge the "Release blueprint vX.Y.Z" PR that release-please opens (README section 18)
5. Do not use app Makefile release commands (`make bump-version`, `make tag-release`) as the source of truth for blueprint releases

`lib/firebase_options_staging.dart` and `lib/firebase_options_production.dart` are committed as stubs so the repo analyzes and tests without Firebase projects. Before running `flutterfire configure` in this repo, run:

```bash
git update-index --skip-worktree lib/firebase_options_staging.dart lib/firebase_options_production.dart
```

Optional features are wrapped in marker lines that init strips when the feature is turned off: `// BEGIN_<NAME>` / `// END_<NAME>` (`# ...` in YAML and other `#`-comment files, `<!-- ... -->` in Markdown). Each marker must sit on its own line. Known names live in `featureRules` in `tool/src/manifest.dart`; a new name must be added there, or `make test` fails (`test/tool/manifest_test.dart`) and init refuses to run.

<!-- END_BLUEPRINT -->

### 2.2 Architecture Enforcement

#### Feature-First Clean Architecture

Every feature lives under `lib/features/<name>/` with up to four layers:

- `domain/`: Freezed entities + **abstract repository interfaces**
- `data/`: Concrete implementations (`Firebase*Repository`)
- `application/`: AsyncNotifier controllers (`@riverpod` code-gen)
- `presentation/`: Pages, widgets, screens

Shared code lives in `lib/core/` (router, theme, domain models, services, error types).

Platform setup and release wiring live outside `lib/` too. When a task touches auth, publishing, or platform configuration, also read `docs/setup.md`, `docs/auth_setup.md`, and the `ios/` / `android/` flavor files before changing code.

#### Strictly Forbidden Patterns

- ❌ `StatefulWidget`: use `ConsumerWidget` / `ConsumerStatefulWidget`
- ❌ Relative imports: use `package:blueprint_app/…` everywhere
- ❌ `SizedBox` for spacing: use `Gap(AppSpacing.pX)`
- ❌ Manual JSON parsing: use `@freezed` with `json_serializable`
- ❌ `print()` / `debugPrint()`: use `AppLogger`
- ❌ `Color.withOpacity()`: use `Color.withValues(alpha:)`
- ❌ Material Icons or `phosphor_flutter`: use `lucide_icons_flutter`
- ❌ Hardcoded user-facing strings: use `context.l10n.<key>` (or `appLocalizationsProvider` outside the widget tree); add keys to `lib/l10n/app_en.arb` and every other ARB
- ❌ `google_fonts` package: fonts are bundled as assets; use `TextStyle(fontFamily: 'Inter')` or `'Inter_24pt'` or `'JetBrainsMono'`
- ❌ Direct `HapticFeedback.*()` calls (except the haptics settings toggle): use `AppHaptics.*(ref)`

### 2.3 State Management: Riverpod 3.x Code-Gen

Every provider uses `@riverpod` or `@Riverpod(keepAlive: true)`:

```dart
// Functional provider
@riverpod
Future<SharedPreferences> sharedPreferences(Ref ref) async => ...;

// Class-based notifier
@riverpod
class ExampleController extends _$ExampleController {
  @override
  FutureOr<List<Item>> build() async => _fetch();

  Future<void> addItem(String item) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async => _fetch());
  }
}
```

**keepAlive providers:** `AuthController`, `FirebaseAuthRepository` (as `AuthRepository`), `FirebaseUserRepository` (as `UserRepository`), `AppAnalyticsRepository` (as `AnalyticsRepository`), `FirebaseRemoteConfigRepository` (as `RemoteConfigRepository`), `RemoteConfigRevision`, `ThemeNotifier`, `LocaleNotifier`, `OnboardingController`.
<!-- BEGIN_ADS -->
Ads (`features/ads/`): `GoogleMobileAdsRepository` (as `AdsRepository`), `AdsSettings`, `AdFree`, `AdsConsentController`, `AdsController`.
<!-- END_ADS -->

After editing annotated classes, run:

```bash
make codegen
```

Commands: use the `make` target; where none exists, `fvm flutter`.

### 2.4 Backend Abstraction Pattern

- **Abstract interfaces** live in `domain/`; controllers and UI depend only on these
- **Firebase implementations** live in `data/`; never imported from domain/application/presentation
- **Error mapping**: every repository method catches backend exceptions and maps them to `Failure` (Network, Cache, Auth, Server, Permission, Unknown)
- **No raw exceptions**: `FirebaseException` must never leak past the data layer

### 2.5 Logging

```dart
class MyRepository {
  static const _log = AppLogger('MyRepository');

  Future<void> doWork() async {
    _log.info('Starting work');
    try {
      // …
    } catch (e, st) {
      _log.error('Work failed', error: e, stackTrace: st);
    }
  }
}
```

- `static const _log = AppLogger('<ClassName>')` at the top of every class
- `.info()` for routine events, `.warning()` for recoverable problems, `.error()` for failures
- `AppLogger.error` (SEVERE) is forwarded to every crash reporter the app includes (see `initLogging`)

### 2.6 Navigation

GoRouter with Riverpod-driven redirect guards in `lib/core/router/app_router.dart`:

- Uses `_RouterRefreshNotifier` with `ref.listen`, which triggers redirects without rebuilding the router instance (preserves bottom nav state)
- Auth gate → if not signed in, redirect to `/onboarding/intro`
- Onboarding gate → if not complete, redirect to `/onboarding/intro`
- Splash shown during cold-start while auth + onboarding state are loading
- `parentNavigatorKey: rootNavigatorKey` covers bottom nav for detail screens

### 2.7 Data Flow & Error Handling

```
UI → Controller (AsyncNotifier) → Repository Interface → Concrete Implementation → Firebase
```

- Controllers use `AsyncValue.guard()` for state transitions
- Always handle all `AsyncValue` states in UI: `when(data:, loading:, error:)`
- Map `Failure` types to user-facing strings in the presentation layer

---

## 3. Technology Stack

### 3.1 Directory Structure

```text
lib/
├── main.dart                   # Entry point for both flavors (env from --flavor)
├── app.dart                    # Root Widget
├── firebase_options_staging.dart     # Generated by flutterfire configure
├── firebase_options_production.dart  # Generated by flutterfire configure
├── l10n/                       # ARB files (app_en.arb template, app_vi.arb); generated/ is gitignored
├── core/
│   ├── config/                 # AppEnv: per-flavor runtime config
│   ├── constants/              # Firestore collection names, app-wide constants
│   ├── data/                   # Shared data implementations
│   ├── domain/                 # Shared abstract interfaces (AnalyticsRepository)
│   ├── errors/                 # Failure union (Freezed)
│   ├── l10n/                   # LocaleNotifier, resolveAppLocale, appLocalizationsProvider, context.l10n
│   ├── presentation/           # MainScaffold, SplashScreen, AppSnackBar
│   ├── providers/              # SharedPreferences, hapticsEnabled
│   ├── router/                 # GoRouter config
│   ├── services/               # SessionLifecycleObserver, NotificationService, timezone sync
│   ├── theme/                  # AppColors, AppSpacing, AppTheme, AppTypography
│   └── utils/                  # AppLogger, AppHaptics
└── features/
    ├── auth/                   # Authentication (anon + Google + Apple)
    ├── onboarding/             # Multi-step FTUX
    ├── home/                   # Home screen (customize per app)
    ├── explore/                # Explore tab
    ├── profile/                # Profile tab
    ├── settings/               # Account, linking, theme, notifications, delete
    ├── notifications/          # Optional notification scheduling wrapper
<!-- BEGIN_ADS -->
    ├── ads/                    # Optional Google AdMob ads and consent
<!-- END_ADS -->
    └── user_profile/           # Firestore user document CRUD
```

Platform setup files:

```text
ios/config/Staging/GoogleService-Info.plist
ios/config/Production/GoogleService-Info.plist
android/app/src/staging/google-services.json
android/app/src/production/google-services.json
```

### 3.2 Package Dependency Rules

The Riverpod stack must be upgraded as a unit:

- `flutter_riverpod: ^3.5.0`
- `riverpod_annotation: ^4.0.8`
- `riverpod_generator: ^4.0.10`

Never change one without the others.

### 3.3 Advanced Environment Configuration

Optional environment-driven platform and analytics overrides:

- `POSTHOG_HOST`: custom PostHog region or self-hosted domain
- `FIREBASE_AUTH_DOMAIN`: custom Firebase Auth redirect domain
- `APP_CHECK_DEBUG_TOKEN_IOS` / `APP_CHECK_DEBUG_TOKEN_ANDROID`: local App Check debug runs

Do not hardcode these values in source. Keep them in env files and read them in entrypoints only.

### 3.4 Testing Standards

- **Coverage** (`make coverage` fails below these; `*.g.dart` and `*.freezed.dart` are excluded):
  - domain (`lib/**/domain/**`): 100%
  - data (`lib/**/data/**`): ≥ 90%
  - application (`lib/**/application/**`, `lib/core/router/**`, `lib/core/config/**`, `lib/core/providers/**`): ≥ 80%
  - A gated file with executable code that no test loads fails the gate
- **Layout** (`make check-test-layout`): `lib/a/b/foo.dart` ↔ `test/a/b/foo_test.dart`, exactly one test file per source file. `scripts/<name>.dart` ↔ `test/scripts/<name>_test.dart`. Exempt: `test/helpers/**`, `test/flutter_test_config.dart`, `integration_test/**`
<!-- BEGIN_BLUEPRINT -->
- **Layout (blueprint only)**: `tool/src/<name>.dart` ↔ `test/tool/<name>_test.dart`
<!-- END_BLUEPRINT -->
- **Markers**: feature-specific tests, imports and helpers go inside the same `BEGIN_<NAME>` / `END_<NAME>` blocks as the `lib/` code they test. Every test file must still compile and keep at least one test after any combination of features is stripped
- **Mocking**: `mocktail` only; providers expose the concrete `Firebase*Repository` types, so mocks implement those classes (see `test/helpers/mocks.dart`); never mock Firebase SDK classes in controller tests. Repository tests use `fake_cloud_firestore` / `firebase_auth_mocks`, with errors injected through `mock_exceptions`
- **Style**: Given-When-Then for all test descriptions (`'Given <state>, When <action>, Then <outcome>'`); `group()` names are the method or route under test
- **Security rules**: Every change to `firestore.rules` or `storage.rules` updates `firebase_tests/`.
- **Cloud Functions**: Every change to `functions/src` updates `functions/test`.
- **Rules and functions tests**: run them with `make test-firebase` (Firebase Emulator; needs the Firebase CLI and Java 21+, not Flutter).
- **Rule**: Never make real network calls in unit tests

```dart
class MockAuthRepository extends Mock implements FirebaseAuthRepository {}

test(
  'Given anonymous user, When signInWithGoogle succeeds, Then user is updated',
  () async { … },
);
```

---

## 4. Security Mandate

**Users only access `users/{userId}`.** Public content is Read-Only.

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    // Add public collection rules below
  }
}
```

Never expose admin or other users' data to the client.

---

## 5. General Behavioral Preferences

1. **Reference existing patterns**: use `lib/features/auth/` as the full 4-layer reference
2. **No speculative abstractions**: build what the task requires, not what might be needed later
3. **No layer-crossing**: presentation never imports from `data/`, domain never imports from `application/`
4. **Run after every change**: `dart format .` then `make analyze`
5. **Update `plans/master_plan.md`** when completing tasks (if present)

---

## Documentation

<!-- BEGIN_BLUEPRINT -->
- `README.md` — blueprint install, scaffold flags and the release-please flow; read before blueprint release or versioning work
- `CHANGELOG.md` — blueprint change history between tags; read before blueprint release work
- `docs/superpowers/` — design specs and plans of past work, dated; read before reopening one of them
<!-- END_BLUEPRINT -->
- `docs/tech.md` — stack, directory structure, architecture rules, flavors, code generation; read before adding a feature or crossing a layer
- `docs/ui_ux.md` — fonts, type scale, colors, spacing, icons, haptics, navigation, widget conventions; read before touching presentation
- `docs/testing_guide.md` — test structure, Mocktail patterns, coverage, rules and integration tests; read before writing a test
- `docs/localization.md` — ARB files, adding a key or a language, feature key prefixes; read before adding a user-facing string
- `docs/setup.md` — Firebase projects, config files, env files, platform setup, first run; read before changing platform or env wiring
- `docs/auth_setup.md` — Google Sign-In, Apple Sign-In, App Check, custom auth domains; read before changing auth
- `docs/release_guide.md` — local QA, beta distribution, App Store and Play Store submission; read before a release task
- `docs/android_signing.md` — Android keystore and Play App Signing; read before changing Android signing
<!-- BEGIN_ADS -->
- `docs/ads_setup.md` — AdMob IDs, consent, store declarations, release guard; read before touching `features/ads/`
<!-- END_ADS -->
- `docs/next_steps.md` — post-scaffold checklist, tabs, AI assistant file, FVM; read when customizing a freshly generated app

## Writing docs

- Docs hold working rules: the rule, its reason, a recipe ("to add an X") and at most one short example. Every line stays true when a feature is added or removed, an internal name changes, a config value changes or a dependency gets a minor upgrade.
- No values copied from the code and no lists that grow: name the file that holds them.
- One home per topic; other docs link to it. Only the everyday commands appear in both `README.md` and `AGENTS.md`.
- A change that alters a rule updates its doc in the same commit.
- A doc line the code contradicts is fixed, or reported with the reason; never left in place silently.
