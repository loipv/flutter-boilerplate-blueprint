# Technical Reference

## Stack

| Layer           | Choice                                         |
| --------------- | ---------------------------------------------- |
| UI              | Flutter (stable, via FVM)                      |
| State           | Riverpod 3.x (`@riverpod` code-gen)            |
| Navigation      | GoRouter + `StatefulShellRoute`                |
| Backend         | Firebase (Auth, Firestore, Storage, Functions) |
<!-- BEGIN_SENTRY -->
| Error tracking  | Sentry                                         |
<!-- END_SENTRY -->
<!-- BEGIN_CRASHLYTICS -->
| Crash reporting | Firebase Crashlytics                           |
<!-- END_CRASHLYTICS -->
<!-- BEGIN_POSTHOG -->
| Analytics       | PostHog                                        |
<!-- END_POSTHOG -->
<!-- BEGIN_FIREBASE_ANALYTICS -->
| Analytics       | Firebase Analytics                             |
<!-- END_FIREBASE_ANALYTICS -->
| Notifications   | Local notifications + timezone sync (optional) |
| DI              | Riverpod providers (no service locator)        |

## Directory Structure

```
lib/
├── main.dart                # Entry point for both flavors
├── app.dart                 # ProviderScope + MaterialApp.router
│
├── l10n/                    # app_en.arb (template), app_vi.arb; generated/ is gitignored
├── core/
│   ├── config/              # AppEnv: per-flavor runtime config
│   ├── constants/           # App-wide constants
│   ├── data/                # Core data impl (analytics fan-out and one file per vendor, Remote Config)
│   ├── domain/              # Core interfaces (AnalyticsRepository, RemoteConfigRepository, ConfigKeys)
│   ├── errors/              # Failure union type
│   ├── l10n/                # LocaleNotifier, resolveAppLocale, appLocalizationsProvider, context.l10n
│   ├── presentation/        # MainScaffold, SplashScreen, shared widgets
│   ├── providers/           # SharedPreferences, haptics, Remote Config revision providers
│   ├── router/              # GoRouter (app_router.dart)
│   ├── services/            # SessionLifecycleObserver, notifications, timezone sync
│   ├── theme/               # AppColors, AppTypography, AppSpacing, AppTheme
│   └── utils/               # AppLogger, AppHaptics
│
└── features/
    ├── auth/                # Authentication (anon + Google + Apple)
    │   ├── domain/          # AuthRepository interface, UserEntity, UserPreferences
    │   ├── data/            # FirebaseAuthRepository
    │   ├── application/     # AuthController
    │   └── presentation/    # AuthButton widget
    ├── onboarding/          # Onboarding flow
    │   ├── domain/          # (via shared prefs; no separate domain file)
    │   ├── data/            # OnboardingRepository (SharedPreferences)
    │   ├── application/     # OnboardingController, OnboardingState
    │   └── presentation/    # IntroView, ThemeSelectionView, LoginPromptView, OnboardingScaffold
    ├── user_profile/        # User data (Firestore)
    │   ├── domain/          # UserRepository interface
    │   ├── data/            # FirebaseUserRepository
    │   └── application/     # currentUserProvider, userRepositoryProvider
    ├── settings/            # App settings and account actions
    │   ├── application/     # SettingsController
    │   └── presentation/    # SettingsScreen
    ├── notifications/       # Notification scheduling wrapper (optional)
<!-- BEGIN_ADS -->
    ├── ads/                 # Google AdMob ads and UMP consent (optional)
    │   ├── domain/          # AdsRepository interface, AdFormat, RewardedOutcome
    │   ├── data/            # GoogleMobileAdsRepository (only place that imports google_mobile_ads)
    │   ├── application/     # AdsController, AdsConsentController, AdsSettings, adFreeProvider
    │   └── presentation/    # AdBanner, AdPrivacyOptionsTile
<!-- END_ADS -->
    ├── home/                # Home tab (replace with your content)
    ├── explore/             # Explore tab (optional; 3+ tab layouts)
    └── profile/             # Profile tab
```

## Architecture Rules

### Feature-First, Clean Architecture

Each feature is self-contained with four sub-layers:

```
domain/      → Entities, repository interfaces, value objects (pure Dart)
data/        → Firebase/HTTP implementations of domain interfaces
application/ → Riverpod controllers, providers, business logic
presentation/→ Widgets only; reads providers, dispatches actions
```

**No cross-layer imports going upward.** Data never imports from presentation. Domain never imports from data.

**Firebase SDK imports are confined to `data/` layers and entrypoints (`main.dart`, `firebase_options_*.dart`).** An analytics or crash-reporting SDK may be imported only in the files `AGENTS.md` section 1.2 names for it, which take precedence over this rule; screen tracking goes through `AnalyticsRepository`, so `core/router/` imports no analytics SDK.

<!-- BEGIN_REMOTE_CONFIG -->
`firebase_remote_config` is confined to `core/data/` and `main.dart`.
<!-- END_REMOTE_CONFIG -->

<!-- BEGIN_ADS -->
`google_mobile_ads` is confined to `features/ads/data/`.
<!-- END_ADS -->

### Riverpod Code-Gen

All providers use `@riverpod` annotation:

```dart
@riverpod
class MyController extends _$MyController {
  @override
  FutureOr<MyState> build() async { ... }
}

@riverpod
Future<List<Item>> items(Ref ref) async { ... }
```

Run `make codegen` after any change to annotated files.

### Error Handling

All exceptions from Firebase (or any external system) are caught at the data layer boundary and mapped to the `Failure` union type:

```dart
// core/errors/failure.dart
@freezed
abstract class Failure with _$Failure {
  const factory Failure.network([String? message]) = NetworkFailure;
  const factory Failure.cache([String? message]) = CacheFailure;
  const factory Failure.auth([String? message]) = AuthFailure;
  const factory Failure.server([String? message]) = ServerFailure;
  const factory Failure.permission([String? message]) = PermissionFailure;
  const factory Failure.unknown([String? message]) = UnknownFailure;
}
```

Controllers return `AsyncValue`; the UI uses `.when(data:, loading:, error:)`.

### GoRouter Auth Guard

The router lives in a `@Riverpod(keepAlive: true)` provider. Auth and onboarding state changes trigger a `redirect` re-evaluation via `_RouterRefreshNotifier` + `ref.listen`, which avoids recreating the router (which resets navigation position).

```
/splash   → loading state
/onboarding/* → not logged in OR onboarding incomplete
/         → logged in + onboarding complete
```

## Key Packages

| Package                                                    | Purpose                                               |
| ---------------------------------------------------------- | ----------------------------------------------------- |
| `flutter_riverpod` + `riverpod_annotation`                 | State management                                      |
| `go_router`                                                | Declarative navigation                                |
| `firebase_core` / `firebase_auth` / `cloud_firestore`      | Firebase                                              |
| `google_sign_in`                                           | Google OAuth                                          |
| `sign_in_with_apple`                                       | Apple Sign-In                                         |
| `freezed` + `json_serializable`                            | Immutable models + JSON                               |
| `flutter_localizations` + `intl`                           | Localization (`gen-l10n`, ARB files)                  |
| `shared_preferences`                                       | Local persistence (onboarding, theme)                 |
| `flutter_local_notifications` + `timezone` + `workmanager` | Optional local notifications and timezone sync        |
| `lucide_icons_flutter`                                     | Icons (do not substitute)                             |
| `gap`                                                      | Spacing (use `Gap(AppSpacing.pN)`: never `SizedBox`)  |
<!-- BEGIN_POSTHOG -->
| `posthog_flutter`                                          | Analytics                                             |
<!-- END_POSTHOG -->
<!-- BEGIN_SENTRY -->
| `sentry_flutter`                                           | Error tracking                                        |
<!-- END_SENTRY -->
<!-- BEGIN_FIREBASE_ANALYTICS -->
| `firebase_analytics`                                       | Analytics (no advertising ID)                         |
<!-- END_FIREBASE_ANALYTICS -->
<!-- BEGIN_CRASHLYTICS -->
| `firebase_crashlytics`                                     | Crash reporting                                       |
<!-- END_CRASHLYTICS -->
<!-- BEGIN_REMOTE_CONFIG -->
| `firebase_remote_config`                                   | Remote Config (feature flags, per-env values)         |
<!-- END_REMOTE_CONFIG -->
<!-- BEGIN_ADS -->
| `google_mobile_ads`                                        | AdMob ads and UMP consent (`features/ads/data/` only) |
<!-- END_ADS -->

## Flavors

Two flavors: `staging` and `production`, selected at build time with `--flavor`. Each flavor has its own display name and Firebase project, and by default its own bundle/application id (`.staging` suffix; init `--shared-app-id` makes staging use the production id, see `docs/release_guide.md`).

One entry point, `lib/main.dart`, serves both flavors:

- `AppEnv.fromFlavor(appFlavor)` (`lib/core/config/app_env.dart`) maps the flavor to an environment and throws if the app was started without `--flavor`.
- `AppEnv` holds the per-environment differences (SDK trace rate, debug SDK logging, App Check debug providers).
- `main.dart` initializes Firebase with `lib/firebase_options_staging.dart` or `lib/firebase_options_production.dart` to match.

Secrets come from `.env.staging` / `.env.production` as `--dart-define` values. The `make run-*` and `make build-*` commands pass the flavor and the matching env file.

## Code Generation

```sh
make codegen
# equivalent to:
fvm flutter pub run build_runner build --delete-conflicting-outputs
```

Generated files (`*.g.dart`, `*.freezed.dart`, `lib/l10n/generated/`) are created by running `make codegen`. Run code generation after changing annotated files and before committing those changes in your app project.

## Logging

```dart
const _log = AppLogger('FeatureName');
_log.info('Something happened');
_log.warning('Unexpected state');
_log.error('Failed', error: e, stackTrace: st);  // auto-forwards SEVERE to the crash reporters
```

Never use `print()` or `debugPrint()`.

## Analytics and Crash Reporting

Analytics goes through `AnalyticsRepository`. `AppAnalyticsRepository` (always present) forwards each call to every vendor the app includes, one file per vendor in `core/data/`, and a failing vendor never stops the others or reaches the caller. Screen views come from one backend-agnostic route observer in `core/router/`. To add a vendor, add a file implementing `AnalyticsRepository` and list it in `analyticsRepositoryProvider`.
<!-- BEGIN_POSTHOG -->

PostHog surveys and its reporting of the resolved app language need PostHog's own `PosthogObserver`, which the router does not install. An app that uses them adds it to the router's observers, exposed from a file in `core/data/` so that `core/router/` still imports no analytics SDK.
<!-- END_POSTHOG -->

Crash reporting has no abstraction: each reporter is wired directly in `main.dart` and in `initLogging` (`core/utils/app_logger.dart`).

<!-- BEGIN_FIREBASE_ANALYTICS -->
Firebase Analytics never collects the advertising ID (an Android manifest flag; on iOS the variant without ad-ID support, selected by the `FIREBASE_ANALYTICS_WITHOUT_ADID` variable under Swift Package Manager, which `make` exports). Builds started from Xcode, such as an Organizer archive, need that variable in Xcode's environment, and a machine that built before the variable was set may need its Xcode caches cleared (see `docs/release_guide.md`). Collection is off in staging debug runs.
<!-- END_FIREBASE_ANALYTICS -->
<!-- BEGIN_CRASHLYTICS -->
Crashlytics collection is off in debug builds. It handles Flutter and async fatal errors, and `AppLogger.error` goes to it as non-fatal. Release symbols are uploaded with `make upload-symbols-staging` / `make upload-symbols-prod` (see `docs/release_guide.md`).
<!-- END_CRASHLYTICS -->
<!-- BEGIN_SENTRY -->
<!-- BEGIN_CRASHLYTICS -->
When Sentry and Crashlytics are both kept, Dart errors reach both, native crashes belong to Crashlytics (Sentry's native crash handling is off), and because Crashlytics' `PlatformDispatcher.onError` returns true, Sentry marks uncaught async errors as handled.
<!-- END_CRASHLYTICS -->
<!-- END_SENTRY -->
