# Changelog

All notable changes to the `flutter-boilerplate-blueprint` template should be documented in this file.

The generated app's `pubspec.yaml` version is separate from the blueprint version. Use this changelog to track scaffold and template changes between blueprint tags.

## [1.6.0](https://github.com/loipv/flutter-boilerplate-blueprint/compare/v1.5.0...v1.6.0) (2026-12-14)


### Features

* **ads:** read the Android AdMob App ID from the env file ([9fe8f68](https://github.com/loipv/flutter-boilerplate-blueprint/commit/9fe8f6890b585d418fbd2b13b56be12d322a01dd))
* **ads:** read the iOS AdMob App ID from the env file ([2662fdf](https://github.com/loipv/flutter-boilerplate-blueprint/commit/2662fdfbe37216d348b110ae61abdeb52f375fea))
* **ads:** release guard reads the AdMob App IDs from the env file ([bd9247a](https://github.com/loipv/flutter-boilerplate-blueprint/commit/bd9247abf0ccbbe363a2295b1b151b878e595de2))
* **analytics:** add Firebase Analytics vendor without advertising ID ([78c0b82](https://github.com/loipv/flutter-boilerplate-blueprint/commit/78c0b82d1b95c1bae3f396e1a49c6bb33fc5b79c))
* **analytics:** fan out analytics calls through AppAnalyticsRepository ([088197c](https://github.com/loipv/flutter-boilerplate-blueprint/commit/088197c1e1b5980dc8c8813f59ca914f28b2c670))
* **analytics:** track screens through AnalyticsRouteObserver ([9558267](https://github.com/loipv/flutter-boilerplate-blueprint/commit/955826735c85fc4256269f883789214bd7eb4c0d))
* **crashlytics:** add Android NDK and iOS dSYM symbol upload ([3b7ac5a](https://github.com/loipv/flutter-boilerplate-blueprint/commit/3b7ac5a12b935417b5b755aa2f7cb5de233ddab6))
* **crashlytics:** add make targets to upload Dart and NDK symbols ([b42a36b](https://github.com/loipv/flutter-boilerplate-blueprint/commit/b42a36b752723757a11d692d404f94265ae6fe1d))
* **crashlytics:** report Flutter, async and logged errors to Crashlytics ([96e5085](https://github.com/loipv/flutter-boilerplate-blueprint/commit/96e5085ae36727a377b971597929fb724fe859ce))
* **deps:** upgrade to Flutter 3.50.2 and latest dependencies ([e0e6b63](https://github.com/loipv/flutter-boilerplate-blueprint/commit/e0e6b6331f02421e679e0002fbb65af5355c367c))
* **init:** add --no-firebase-analytics and --no-crashlytics ([40e4efc](https://github.com/loipv/flutter-boilerplate-blueprint/commit/40e4efc158c1b59321fcab0efb1171782dcf1edd))


### Bug Fixes

* **ads:** order the AdMob phase after Info.plist processing and validate App ID format ([e43dfce](https://github.com/loipv/flutter-boilerplate-blueprint/commit/e43dfce4093d1d1b08faacb9ac603549791bc6b0))
* **ads:** warn on a sample App ID in production release builds ([a3ed88c](https://github.com/loipv/flutter-boilerplate-blueprint/commit/a3ed88c1be1ac313adae11a946bd437d930bd162))
* **analytics:** apply Firebase parameter limits before logEvent ([c34873c](https://github.com/loipv/flutter-boilerplate-blueprint/commit/c34873ca738d6b08ef2b2c83e6a239c565dad337))
* **analytics:** build iOS without ad-ID support under Swift Package Manager ([2bdae5d](https://github.com/loipv/flutter-boilerplate-blueprint/commit/2bdae5dac4e2d596c7d777c89c635f56b5d65e01))
* **crashlytics:** find the run script in Flutter's SourcePackages for archive builds ([dc4e25d](https://github.com/loipv/flutter-boilerplate-blueprint/commit/dc4e25d2de68b9b2ddb18783da628da1490b1f4a))
* **crashlytics:** keep dart:async inside the Crashlytics block ([b907b19](https://github.com/loipv/flutter-boilerplate-blueprint/commit/b907b19010f98e570853a057269693bffa346391))
* **crashlytics:** keep log forwarding fully guarded and print once ([821695b](https://github.com/loipv/flutter-boilerplate-blueprint/commit/821695b0bc0f9bdeb28f10ad7a359b68e7b6fcfd))
* **crashlytics:** keep the symbol upload targets inside their markers ([0723090](https://github.com/loipv/flutter-boilerplate-blueprint/commit/07230906622028f85a3bc53f6e20e78298b05dee))
* **crashlytics:** skip symbol upload in Debug and scope the NDK setting to release ([d0b1b41](https://github.com/loipv/flutter-boilerplate-blueprint/commit/d0b1b41c4579249d40a33da7ccab6ec27604ef60))
* **crashlytics:** swallow failed reports and keep main running when collection setup fails ([4d358cc](https://github.com/loipv/flutter-boilerplate-blueprint/commit/4d358cc0abeda79c67327847e9ccc9a7676b4dad))
* **crashlytics:** upload NDK symbols without recompiling the Dart code ([e4d4d01](https://github.com/loipv/flutter-boilerplate-blueprint/commit/e4d4d015b5472a724fe64c3f7079ccc40a0abb3d))
* **deps:** keep Android minSdk at Flutter's default and refresh docs ([651cda3](https://github.com/loipv/flutter-boilerplate-blueprint/commit/651cda3c7a94e5a54233a2f8818f346924abfede))
* **deps:** keep material_ui out of the ads block and stripped router tests lint-clean ([b9bc55b](https://github.com/loipv/flutter-boilerplate-blueprint/commit/b9bc55b770fafa30238f04dcc901138a1ae674cf))
* **deps:** use a well-formed placeholder Firebase API key for integration tests ([5f52ba8](https://github.com/loipv/flutter-boilerplate-blueprint/commit/5f52ba8c53aa7cfca62b808fd94fd8042456f01e))
* **init:** format the generated app and collapse blank lines left by marker removal ([4d755fa](https://github.com/loipv/flutter-boilerplate-blueprint/commit/4d755fa3c72567a39cb1d41035abc6662bafe4df))
* **init:** make the AD_ID removal robust and verify its absence ([d30ad0a](https://github.com/loipv/flutter-boilerplate-blueprint/commit/d30ad0ae428e44647c03b6692d0abdfc717ed55b))
* **integration:** use an emulator API key that secret scanning does not flag ([9bf0d14](https://github.com/loipv/flutter-boilerplate-blueprint/commit/9bf0d14e771b9937fdfc29cf9aa7f2630f1a7f11))


### Refactoring

* **analytics:** fan out to vendors concurrently and guard the route observer ([ab36dc4](https://github.com/loipv/flutter-boilerplate-blueprint/commit/ab36dc4fd9c25bb8c4034cf8f2c1ceb5654520ee))

## [1.5.0](https://github.com/loipv/flutter-boilerplate-blueprint/compare/v1.4.0...v1.5.0) (2026-11-15)


### Features

* **init:** strip release-please version markers ([b0a7ab2](https://github.com/loipv/flutter-boilerplate-blueprint/commit/b0a7ab2e6c37901f122393d875fab26f78c13629))
* **make:** add project clean targets ([3dba67d](https://github.com/loipv/flutter-boilerplate-blueprint/commit/3dba67d43a968732cc8483fa77f2d69c498bf4b0))


### Bug Fixes

* **ci:** address release automation review minors ([357f3a3](https://github.com/loipv/flutter-boilerplate-blueprint/commit/357f3a3fe883350fce4d2983d03c35ef8bca09f7))
* **ci:** let release-please label its PR and document editing release notes ([9685871](https://github.com/loipv/flutter-boilerplate-blueprint/commit/96858719413000412ccbf61678aa65ed1d23c3a4))
* **readme:** keep one version per line in release-please blocks ([6228b4c](https://github.com/loipv/flutter-boilerplate-blueprint/commit/6228b4ce68c4a863de667fd0bf3e5af947d23746))

## v1.4.0 - 2026-11-12

### Added

- Localization with Flutter `gen-l10n`: English (`app_en.arb`, template and fallback) and Vietnamese (`app_vi.arb`), `l10n.yaml`, and `lib/core/l10n/` (`resolveAppLocale`, `localeProvider`, `appLocalizationsProvider`, `context.l10n`). Every user-facing string, the auth failure messages and the daily reminder notifications are translated. The background timezone isolate resolves the language from the stored preference. See `docs/localization.md`.
- Settings > Appearance > Language: System (matches the device language, falls back to `en`) or a supported locale. The choice is stored in SharedPreferences (`locale_code`) and written to `users/{uid}.preferences.languageCode` (`null` for System) for server-side use.
- `make check-l10n` (`scripts/check_l10n.dart`): fails on missing or extra keys and on placeholder mismatches between ARB files. It is part of the release checks and `ci.yml`.
- `init --no-<feature>` removes that feature's ARB keys (`notifications*`, `ads*`, `apple*`, `google*`, `anon*`) and their `@key` metadata. `--title` / `--description` rename `appTitle` / `appDescription` in every ARB. `blueprint.yml` scaffolds a `--no-anon` variant.

### Changed

- `make setup` and `make codegen` run `fvm flutter gen-l10n` before `build_runner`. `lib/l10n/generated/` is gitignored.
- `pubspec.yaml` adds `flutter_localizations` and `generate: true`. `ios/Runner/Info.plist` lists `CFBundleLocalizations` (`en`, `vi`); add every new locale there.
- `UserPreferences` has a nullable `languageCode` field.
- `init` rejects `{` and `}` in `--title` and `--description`, since both end up in ARB messages.
- Bare `make` shows `help`.

### Fixed

- Completing onboarding keeps the stored preferences. Before, it reset `notificationTime` and turned `hapticsEnabled` back on.
- Settings no longer crashes for a user with an empty display name; the account tile falls back to the email, then to "Guest".
- Daily reminders are rescheduled only when the language actually changes, and reschedule errors are logged.

### Upgrading from v1.3.0

- Apps generated from v1.3.0 or earlier do not get localization automatically. To port it, copy `l10n.yaml`, `lib/l10n/`, `lib/core/l10n/` and `scripts/check_l10n.dart`, apply the `pubspec.yaml`, `Info.plist`, `Makefile` and `.gitignore` changes above, and move hardcoded strings to the ARB files.
- The onboarding and empty display name fixes apply to older apps too; port `onboarding_controller.dart` and `settings_screen.dart` if needed.

## v1.3.0 - 2026-11-11

### Added

- Google AdMob ads (optional init feature `--no-ads`, marker `ADS`): adaptive banner on Home, interstitial, rewarded and app open formats through `AdsController`, UMP consent (GDPR message, IDFA explainer, Settings privacy options tile), Remote Config kill switches (the `ads_enabled` master is read once per launch), a frequency cap, and the `adFreeProvider` hook for "remove ads" purchases. Env vars `ADS_ENABLED`, `ADMOB_*` and `ADS_DEBUG_GEOGRAPHY`; staging and non-release builds always use Google test IDs.
- `make check-ads-config` (`scripts/check_ads_config.dart`): runs before `release-preflight`, `build-prod-ipa` and `build-prod-aab`; fails on sample App IDs, Google test unit IDs and a missing production App ID.
- `docs/ads_setup.md`. `tool/verify_init.sh` checks the ads result, and `blueprint.yml` scaffolds `--no-ads` and `--no-remote-config` variants.

## v1.2.0 - 2026-11-11

### Added

- Optional Firebase Remote Config feature (marker `REMOTE_CONFIG`, init flag `--no-remote-config` removes it): `RemoteConfigRepository`, `ConfigKey<T>` / `ConfigKeys` (typed `String`, `bool`, `int`, `double` keys), `FirebaseRemoteConfigRepository`, and `ref.watchConfig(key)` backed by `RemoteConfigRevision`. Startup activates cached values and runs one background fetch per launch; new values apply in the same session. `AppEnv.remoteConfigMinFetchInterval` is 5 minutes for staging and 1 hour for production.
- Per-environment values through the custom signal `environment` (`REMOTE_CONFIG_ENV` in `.env`, or the flavor name), so conditions work with one shared Firebase project.
- `API_BASE_URL` env var feeding the `ConfigKeys.apiBaseUrl` default. It stays when Remote Config is removed.
- `docs/setup.md` Remote Config section.
- `FakeRemoteConfigRepository` in `test/helpers/fakes.dart`; `docs/testing_guide.md` shows how to override `remoteConfigRepositoryProvider` in widget tests.

## v1.1.0 - 2026-11-11

### Added

- Test suite: one test file per `lib/` source file (`lib/a/b/foo.dart` ↔ `test/a/b/foo_test.dart`), with repository tests on `fake_cloud_firestore` / `firebase_auth_mocks` / `mock_exceptions`, router, widget and app flow tests, and shared helpers in `test/helpers/` (`fakes.dart`, `mocks.dart`, `pump_app.dart`).
- `make check-test-layout` (`scripts/check_test_layout.dart`): fails on a test file whose source file does not exist.
- `make coverage` (`scripts/coverage_gate.dart`): runs the tests with coverage and fails below domain 100%, data 90%, application 80%, or on a gated file no test loads. `ci.yml` and `tool/verify_init.sh` run both.
- `make test-firebase`: runs the Firestore and Storage rules tests (`firebase_tests/`) and the Cloud Functions tests (`functions/test/`, calling each v2 function's `.run()`) with `vitest` on the Firebase Emulator under the `demo-test` project. Needs the Firebase CLI and Java 21+, not Flutter. After `--no-functions` only the rules tests run. `ci.yml` runs it in a `firebase` job in parallel with `test`.
- `make test-integration DEVICE=<id>`: runs `integration_test/` (returning-user settings, sign-out and guest onboarding flows) on an iOS simulator or Android emulator against the Firebase Auth and Firestore emulators under `demo-test`. It writes gitignored placeholder staging Firebase configs only where none exist (`scripts/integration_stubs.sh`). The debug Android manifest allows cleartext traffic so the emulator can reach `http://10.0.2.2`; release builds are unchanged.
- `integration.yml`: a manual (`workflow_dispatch`) workflow that runs `make test-integration` on an API 34 Android emulator. It ships in generated apps. Setup, troubleshooting and what stays manual (Google and Apple Sign-In) are in `docs/testing_guide.md`.

### Changed

- `ci.yml`'s `test` job runs the test layout check and the coverage gate (`make check-test-layout coverage`) instead of plain `make test`. `tool/verify_init.sh` runs both too.
- `make release-preflight` runs format, analyze, the test layout check and the coverage gate. Format covers only the source folders (`lib`, `test`, `scripts`, `tool`, `integration_test`), so ignored build caches no longer break it.
- `make setup` also installs the `firebase_tests/` dependencies.
- `FirebaseAuthRepository` takes `GoogleSignIn` and an Apple credential function through its constructor, and `PostHogAnalyticsRepository` takes a `Posthog` instance, so tests can inject them. The providers pass the real instances; behavior is unchanged.
- `firebase.json` has an `emulators` block (project `demo-test` in tests), and its functions `ignore` list excludes `test` and `vitest.config.mts`. init with `--no-functions` also removes `emulators.functions`.
- Cloud Functions initialize the default Admin app only once.

### Fixed

- Google sign-in rethrows a `Failure` from the repository as is, instead of wrapping it as an unknown failure.
- `savePreferences` writes a nested `preferences` map. It used dotted keys in `set()`, which real Firestore stored as literal top-level field names.
- `SettingsController` stays alive across async preference writes, so a write no longer throws `UnmountedRefException`.
- `OnboardingScaffold` no longer reads `GoRouterState` during redirects.
- User documents with Firestore `Timestamp` fields now parse. Before, the profile was `null` for real users, so their preferences never loaded.
- The haptics preference is respected when nothing else listens to the profile (for example in apps built with `--no-notifications`). `hapticsEnabled` is now kept alive and `App` listens to it, so `AppHaptics` reads see the stored setting instead of the default `true`.
- `UserEntity.toJson()` serializes `preferences` as a nested map, so `fromJson(toJson())` round-trips.

### Removed

- `SettingsController.deleteAccount`, which nothing called. The Settings screen calls `AuthController.deleteAccount` and shows its error.

### Breaking / manual follow-up

- Apps generated from `v1.0.0` or earlier keep the bugs listed under Fixed until they port the fixes. The `savePreferences` and `Timestamp` bugs also exist in `v0.9.0`.
- Documents written by apps generated from older blueprint versions may carry literal top-level `preferences.<field>` keys from the old `savePreferences`. They are no longer written; apps can migrate them into the nested `preferences` map or ignore them.

## v1.0.0 - 2026-11-11

### Changed

- The app now lives at the repo root (`lib/`, `ios/`, `android/`, `test/`, `functions/`, `Makefile`, docs) instead of under `template/`. The repo is a runnable Flutter + Firebase app with fixed placeholder values (package `blueprint_app`, application id `com.example.blueprint_app`).
- `tool/init.dart` renames the boilerplate in place (package name, organization for the bundle/application id, display name, description, and seven feature toggles). `scaffold.sh` is now a thin script that clones the blueprint and runs `tool/init.dart`.
- Sentry now runs only when `SENTRY_DSN` is set; a missing DSN runs the app without Sentry.
- `lib/main_staging.dart` and `lib/main_production.dart` are merged into one `lib/main.dart`. The environment comes from the build flavor (`appFlavor`) through `AppEnv` in `lib/core/config/app_env.dart`; starting without `--flavor` fails fast. The Makefile no longer passes `-t` or `--dart-define=APP_ENV`. A flavor whose Firebase options file is still a stub stops at startup with the `flutterfire configure` command to run.
- `make setup` writes a stub `lib/firebase_options_<env>.dart` for each missing flavor (`make firebase-stubs`), so a fresh clone of a generated app compiles; `ci.yml` relies on it instead of an inline stub step.
- `functions/package-lock.json` and `pubspec.lock` are now committed.
- Blueprint and app docs are merged for the root layout.

### Added

- `--shared-app-id` init option (and prompt, default off): staging uses the production bundle/application id so staging builds can go to the same TestFlight / Play Console app. Trade-offs are in `docs/release_guide.md`.
- `make build-staging-ipa` and `make build-staging-aab`.
- init refuses to turn off all three sign-in methods (Apple, Google, anonymous), and fails before any write on a marker name it does not know (for example a typo like `BEGIN_POSTHOGG`). A test checks that every marker in the repo has a known name.
- Complete `ios/` and `android/` platform folders.
- Seed tests under `test/` and CI: `ci.yml` (analyze + test) and `blueprint.yml` (runs `tool/verify_init.sh` for three init combinations).

### Fixed

- `scaffold.sh` honors `BLUEPRINT_REF` when run from a local clone, prints the ref it uses, and explains how to scaffold a pre-v1.0.0 tag instead of failing in init. The `curl` one-liner no longer mistakes the current directory for a local blueprint clone.

### Removed

- Scaffold options: tab count, color presets, AI tool choice, and FVM choice.
- `CODEX.md` (Codex reads `AGENTS.md`).

### Breaking / manual follow-up

- The `scaffold.sh` shipped in tags `v0.6.0` to `v0.9.0` clones `main` and reads `template/`, so those `v0.x` one-liners no longer work. Use the `main` one-liner or set `BLUEPRINT_REF`.
- Generated apps no longer get a `CODEX.md` / `GEMINI.md` choice; `CLAUDE.md` and `AGENTS.md` are the only AI instruction files.

## v0.9.0 - 2026-05-20

### Changed

- Adopted Riverpod 3.x provider naming convention: `themeNotifierProvider` renamed to `themeProvider` across the template (riverpod_generator 3.x drops the `Notifier` suffix automatically). Generated `.g.dart` files will produce the new name after running `make codegen`.
- `main_staging.dart` and `main_production.dart` now use `DefaultFirebaseOptions.currentPlatform` instead of flavor-specific `StagingFirebaseOptions`/`ProductionFirebaseOptions` — aligns with the standard FlutterFire CLI output.

### Added

- `template/assets/icons/app_logo.png` ships a default app logo asset.

## v0.8.1 - 2026-05-20

### Changed

- Docs polish: added FlutterFire CLI prerequisite to setup docs and shipped a `template/README.md` for scaffolded projects.

## v0.7.0 - 2026-05-19

### Fixed

- Scaffolded apps no longer fail to compile when feature flags are disabled. Previously `USE_POSTHOG`, `USE_SENTRY`, `USE_APPLE`, `USE_GOOGLE`, and `USE_ANON` either silently removed the package from `pubspec.yaml` while leaving every code reference intact (compile error), or did nothing at all (`USE_ANON`). Now scaffold.sh strips matching `BEGIN_<FLAG>/END_<FLAG>` blocks in template files for each disabled feature.
- Scaffolded apps no longer keep the `notificationTime` field in `user_preferences.dart` when notifications are disabled. The `BEGIN_NOTIFICATIONS_PREF` markers existed in the template but were never stripped by `scaffold.sh`.

### Changed

- `USE_APPLE`, `USE_GOOGLE`, `USE_ANON` are now UI-toggle flags: when disabled, the relevant sign-in UI is hidden but the `sign_in_with_apple` / `google_sign_in` packages stay installed and the auth interface methods remain. This is intentional — full code stripping for these three flags requires cross-cutting interface/impl/controller markers and was deferred to keep the v0.7.0 change safe and verifiable.
- `USE_POSTHOG=false` now keeps `PostHogAnalyticsRepository` as a no-op implementation of `AnalyticsRepository`. The class + provider remain so callers (e.g. `FirebaseAuthRepository`) work unchanged; only the SDK calls become no-ops.
- `USE_SENTRY=false` strips `SentryFlutter.init` wrapping; a `BEGIN_NO_SENTRY` block in each `main_*.dart` provides the fallback bare `runApp(...)` call.
- `scaffold.sh` `strip_marked_block` helper now guards `[ -f "$file" ] || return 0` so strips on files that may not exist (e.g. removed by a prior strip) no longer error.

### Breaking / manual follow-up

- None — but generated apps may show analyzer warnings about unused imports/parameters when many flags are disabled at once. These are non-blocking and easily resolved with a `dart fix --apply`.

## v0.6.0 - 2026-05-19

### Added

- `template/AGENTS.md` is now shipped to every generated app. The AI bootloader (`CLAUDE.md` / `CODEX.md` / `GEMINI.md`) referenced `AGENTS.md` as required reading, but the file was missing from `template/`, leaving generated apps without "full rules" documentation.

### Fixed

- `scaffold.sh` now correctly replaces `__APP_PACKAGE__` (and other tokens) in files living under `lib/.../data/` directories and in `.firebaserc`. The previous binary-file skip used `file "$path" | grep 'data'`, which matched the literal string `data` in the printed pathname (e.g. `lib/core/data/...`) or in `file`'s output for JSON files (`JSON data`), causing those files to be skipped entirely. Fixed by using `file -b` (brief, no filename) and tightening the skip pattern to `(font|executable|compiled)`.
- `template/Makefile` no longer hardcodes `DEVICE=iPhone` and `RELEASE_DEVICE=device-id` defaults. The `-d` flag is now only passed when the user explicitly sets `DEVICE=` or `RELEASE_DEVICE=`, letting Flutter pick the device by default.
- `template/Makefile` no longer enumerates each env var by name. A new `dart_defines` Make function reads every `KEY=VALUE` line from the env file and emits `--dart-define=KEY=VALUE` flags automatically. Adding a new variable to `.env.staging` / `.env.production` no longer requires editing the Makefile.
- `template/Makefile` now falls back to a top-level `.env` file when `.env.staging` or `.env.production` is missing, simplifying quick local experiments.

### Changed

- Blueprint repo URL updated from `sandeshan/flutter-firebase-blueprint` to `loipv/flutter-boilerplate-blueprint` across `scaffold.sh`, `README.md`, `CHANGELOG.md`, `AGENTS.md`, `CLAUDE.md`, `CODEX.md`, `template/docs/setup.md`, and `template/docs/next_steps.md`.
- Removed redundant `template/BLUEPRINT_VERSION.md`. The file is always overwritten by `scaffold.sh` at scaffold time, so the template copy was dead weight.

### Breaking / manual follow-up

- None

## v0.5.0 - 2026-04-11

### Fixed

- `template/pubspec.yaml` now uses a compatible `freezed` 3.x / `freezed_annotation` 3.x pair, fixing `flutter pub get` failures caused by the `riverpod_generator` 4.x and `freezed` 2.x `source_gen` conflict.
- `template/lib/core/data/posthog_analytics_repository.dart`, `template/lib/features/auth/data/firebase_auth_repository.dart`, and `template/lib/features/user_profile/data/firebase_user_repository.dart` now expose concrete repository types from their `@Riverpod` providers, fixing `InvalidTypeException` failures during code generation on refreshed Riverpod generator versions.
- `template/lib/core/services/notification_service.dart` now uses the current `flutter_local_notifications` named-argument APIs required by the upgraded notifications package set.
- `template/lib/main_staging.dart` and `template/lib/main_production.dart` now match the current `posthog_flutter` and `firebase_app_check` APIs, including the renamed production App Check provider classes.

### Changed

- `template/pubspec.yaml` now refreshes the blueprint's shared package constraints to current stable versions across Riverpod, GoRouter, Firebase, analytics/monitoring, notifications, and codegen tooling.
- Generated apps now target Dart `^3.11.0` to satisfy the upgraded package set.

### Breaking / manual follow-up

- Generated apps now require a Dart/Flutter toolchain compatible with Dart `3.11.x`.

## v0.3.0 - 2026-04-11

### Fixed

- `template/pubspec.yaml` now uses a compatible `freezed` 3.x / `freezed_annotation` 3.x pair and raises the generated app Dart SDK floor to `^3.11.0`, fixing `flutter pub get` failures caused by the `riverpod_generator` 4.x and `freezed` 2.x `source_gen` conflict.

### Changed

- `template/pubspec.yaml` now refreshes the blueprint's shared package constraints to current stable versions across Riverpod, GoRouter, Firebase, analytics/monitoring, notifications, and codegen tooling, and raises the generated app Dart SDK floor to `^3.11.0` to satisfy those newer packages.
- `scaffold.sh` now makes every feature yes/no prompt explicitly default to `yes`, matching the prompt text and intended scaffold flow.
- `scaffold.sh` now centralizes the blueprint Flutter SDK pin in a single constant and, when FVM is enabled, defaults to that tested version while offering an explicit opt-in for the latest stable channel.
- `scaffold.sh` now shows the selected FVM SDK in the scaffold summary before project creation.
- `README.md` now documents the FVM SDK choice and explains why the scaffold defaults to a blueprint-tested Flutter version.
- `template/docs/setup.md` now documents the FVM SDK choice and uses the supported `bash -c "$(curl ...)"` scaffold command.

### Breaking / manual follow-up

- None

## v0.2.1 - 2026-04-11

### Fixed

- `scaffold.sh` now initializes and checks prerequisite flags before the interactive feature prompts, preventing `HAS_FVM: unbound variable` failures during setup.
- `scaffold.sh` now defaults the output directory prompt to the current working directory plus the generated package name instead of hardcoding `~/Dev/<package>`.
- `scaffold.sh` now fails fast with a clear message when invoked under `sh`, avoiding confusing runtime errors from Bash-only syntax.

### Changed

- `README.md` now documents `bash -c "$(curl ...)"` as the supported remote invocation and explicitly states that the scaffold requires Bash.
- `README.md` now documents the output directory default as `<current-dir>/<package>`.

### Breaking / manual follow-up

- None

## v0.2.0 - 2026-04-11

### Fixed

- `scaffold.sh` now writes interactive prompt text directly to the terminal so the "App identity" questions display correctly when the script is run via `sh -c "$(curl ...)"`.

### Changed

- `README.md` now uses relative Markdown links for blueprint release files instead of local machine file paths.

### Breaking / manual follow-up

- None

## v0.1.0 - 2026-04-06

Initial tagged blueprint release.

### Added

- Feature-first Flutter + Firebase starter template with Riverpod 3.x, auth, onboarding, theming, optional notifications, and release tooling
- Interactive `scaffold.sh` flow for generating new apps from the blueprint
- Stable blueprint versioning via `BLUEPRINT_VERSION` in `scaffold.sh`
- `BLUEPRINT_VERSION.md` stamped into generated apps
- Blueprint-level `CHANGELOG.md` for tracking scaffold changes between tags

### Changed

- README now documents the blueprint release workflow for bumping version, updating the changelog, committing, tagging, and pushing
- README now treats `main` as the default install path and uses tags for reproducible older blueprint snapshots

### Breaking / manual follow-up

- None
