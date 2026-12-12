# Upgrade Dependencies to Latest Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move the blueprint to Flutter 3.50.2 and the latest pub, npm and GitHub Actions versions on one branch, then retire the 10 open Dependabot PRs.

**Architecture:** One branch, `chore/upgrade-deps-latest`, with commits grouped by ecosystem: SDK pin → pub (in three dependency clusters) → `functions/` → `firebase_tests/` → Actions. The existing test suites act as the regression tests, so each task re-runs the gate for its ecosystem rather than writing new tests, except where Review Focus adds one.

**Tech Stack:** Flutter/Dart via FVM, Riverpod 3 code-gen, freezed, Firebase (FlutterFire), Node 22 + TypeScript + vitest, GitHub Actions, release-please.

**Spec:** `docs/superpowers/specs/2026-12-10-upgrade-deps-latest-design.md`

## Global Constraints

- Flutter SDK: `3.50.2` stable, everywhere the old `3.41.4` appears (excluding older specs/plans under `docs/superpowers/`).
- Use `fvm flutter` / `fvm dart` or the `make` targets. Never bare `flutter`.
- Node runtime stays `22`. `@types/node` stays on the latest `^22`.
- Every package migration preserves current runtime behavior. Do not loosen lint rules, the coverage gate thresholds or the layout check.
- Keep the `# BEGIN_X` / `# END_X` markers in `pubspec.yaml` intact around their packages (`REMOTE_CONFIG`, `POSTHOG`, `SENTRY`, `NOTIFICATIONS`, `ADS`).
- Project rules from `AGENTS.md` still apply to any code touched: absolute imports, `Gap`, Lucide icons, `AppLogger`, `withValues(alpha:)`, Firebase SDK only in `data/` and entrypoints.
- Commit prefix for every commit on the branch: `chore(deps):` (or `docs:` for docs-only). The **PR title** is `feat(deps): upgrade to Flutter 3.50.2 and latest dependencies` (squash merge, so release-please cuts v1.6.0).
- If a major can't be adopted (it doesn't support the new SDK, or the migration needs a redesign), stay on the newest version that works and add a line to `docs/superpowers/plans/2026-12-10-upgrade-deps-latest.notes.md` with the package, the version used and the reason. That file is the source for the PR description.
- For each major, read its changelog or migration guide (Context7 first, then the package's CHANGELOG) before editing code.

**The Flutter gate** (referred to below as "the Flutter gate"):

```bash
make codegen && make release-preflight
```

Expected: format, analyze, l10n check, layout check and coverage gate all pass, with no new analyzer infos or warnings compared with `main`.

## Review Focus

1. **Generated apps with optional features stripped**: an app scaffolded with `--no-notifications --no-posthog --no-sentry --no-remote-config --no-ads` must still resolve and pass. The unit suite only covers the full blueprint. Covered by Task 5 Step 3.
2. **Native builds**: Flutter 3.50 may raise the minimum AGP, Kotlin, Gradle or iOS deployment target, and plugin majors (notifications, workmanager, permission_handler, ads) may raise `minSdk` or need manifest/Info.plist changes. Unit tests never build native code. Covered by Task 5 Step 2.
3. **Notifications and background work**: `lib/core/services/notification_service.dart` and `lib/core/services/timezone_sync_service.dart` have no tests, and flutter_local_notifications 21→23 and workmanager 0.9→0.10 both change APIs. Scheduled reminders and the background timezone sync callback must behave as before. Covered by Task 4 Step 4.
4. **Router observers and redirects**: `lib/core/router/app_router.dart` mixes go_router 18, Sentry 10 and PostHog 6 observers. Auth redirects and screen tracking must stay the same. Covered by Task 3 Step 3.
5. **Functions output under TypeScript 7**: the emitted `functions/lib/*.js` must still be Node16-module JS that the Functions emulator loads. Covered by Task 6 Step 4.

---

### Task 1: Pin Flutter 3.50.2

**Files:**
- Modify: `.fvmrc`
- Modify: `.github/workflows/ci.yml`, `.github/workflows/integration.yml`, `.github/workflows/blueprint.yml` (`flutter-version:`)
- Modify: `README.md:153`, `docs/next_steps.md:140`
- Modify: `pubspec.yaml` (`environment.sdk`, only if needed)
- Modify: `pubspec.lock`

**Interfaces:**
- Produces: an SDK that every later pub task resolves against.

- [ ] **Step 1: Switch the SDK**

Run: `fvm use 3.50.2 --force` and `fvm flutter --version`
Expected: prints `Flutter 3.50.2 • channel stable`. `.fvmrc` contains `"flutter": "3.50.2"`.

- [ ] **Step 2: Replace `3.41.4` with `3.50.2`** in the three workflows, `README.md:153` and `docs/next_steps.md:140`.

Run: `grep -rn "3\.41\.4" --exclude-dir={.git,node_modules,build,.dart_tool,superpowers} .`
Expected: no matches outside `pubspec.lock`.

- [ ] **Step 3: Resolve with the current constraints**

Run: `fvm flutter pub get`
Expected: succeeds. If `environment.sdk: ^3.11.0` produces a resolution or language-version warning, raise it to the Dart version that ships with 3.50.2 (`fvm dart --version`), as `^<major>.<minor>.0`.

- [ ] **Step 4: Run the Flutter gate**

Expected: passes. Fix any new analyzer diagnostics that come from the new SDK's lints.

- [ ] **Step 5: Commit**

```bash
git add .fvmrc .github/workflows README.md docs/next_steps.md pubspec.yaml pubspec.lock lib test
git commit -m "chore(deps): pin Flutter 3.50.2"
```

### Task 2: Code-gen and state stack

Packages: `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator`, `freezed` (3→4), `freezed_annotation`, `json_annotation`, `json_serializable`, `build_runner`.

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock`
- Modify (freezed 4 migration): `lib/core/errors/failure.dart`, `lib/features/auth/domain/user_entity.dart`, `lib/features/auth/domain/user_preferences.dart`, `lib/features/onboarding/application/onboarding_state.dart`
- Modify: any `@riverpod` file flagged by analyze after the generator bump
- Modify: `AGENTS.md:231-233` (Riverpod version lines)
- Regenerate: `*.g.dart`, `*.freezed.dart`

**Interfaces:**
- Consumes: Task 1 SDK.
- Produces: the `Failure` union and the domain models with the same public constructors, fields and `when`/`map`/pattern-matching surface that callers use today. If freezed 4 removes a member that callers use, update the callers rather than adding shims.

- [ ] **Step 1: Raise the constraints** for the eight packages to their latest versions (`fvm flutter pub outdated` "Latest" column) and run `fvm flutter pub get`.
Expected: resolves.

- [ ] **Step 2: Regenerate**

Run: `make codegen`
Expected: build_runner completes with no errors.

- [ ] **Step 3: Migrate to freezed 4** per its migration guide until `make analyze` is clean.

- [ ] **Step 4: Update `AGENTS.md:231-233`** to the new caret constraints.

- [ ] **Step 5: Run the Flutter gate**
Expected: passes.

- [ ] **Step 6: Commit**

```bash
git add -A pubspec.yaml pubspec.lock lib test AGENTS.md
git commit -m "chore(deps): upgrade riverpod, freezed 4 and code-gen stack"
```

### Task 3: Firebase, routing and monitoring

Packages: `firebase_core` (→5), `firebase_auth` (→7), `cloud_firestore` (→7), `firebase_app_check` (→0.5), `firebase_remote_config` (→7), `go_router` (→18), `sentry_flutter` (→10), `sentry_dart_plugin`, `posthog_flutter` (→6), and test doubles `fake_cloud_firestore`, `firebase_auth_mocks` (→0.16), `mock_exceptions`.

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock`
- Modify: `lib/main.dart`, `lib/core/router/app_router.dart`, `lib/core/utils/app_logger.dart`, `lib/core/data/posthog_analytics_repository.dart`, `lib/core/data/firebase_remote_config_repository.dart`, `lib/core/presentation/main_scaffold.dart`, `lib/features/profile/presentation/profile_screen.dart`, `lib/features/onboarding/presentation/intro_view.dart`, `lib/features/onboarding/presentation/theme_selection_view.dart`, plus any `data/` file analyze flags
- Test: `test/core/router/app_router_test.dart`, `test/core/data/posthog_analytics_repository_test.dart`, `test/core/data/firebase_remote_config_repository_test.dart`, `test/features/auth/data/firebase_auth_repository_test.dart`

**Interfaces:**
- Consumes: Task 2 models and providers.
- Produces: unchanged repository interfaces in `domain/`. Only `data/`, router and entrypoint code changes.

- [ ] **Step 1: Raise the constraints** to latest and run `fvm flutter pub get`.
Expected: resolves.

- [ ] **Step 2: Migrate** each package per its migration guide until `make analyze` is clean. Keep Sentry and PostHog imports inside `core/data/`, `core/router/` and entrypoints, as `AGENTS.md:19` requires.

- [ ] **Step 3: Pin router behavior (Review Focus 4).** In `test/core/router/app_router_test.dart`, make sure tests exist that assert:
  - a signed-out user hitting a protected route is redirected to the sign-in route;
  - a signed-in user hitting the sign-in route is redirected to home;
  - the router's `observers` include the Sentry and PostHog navigator observers.

  Add any that are missing, using the route names already in `app_router.dart`. Run `fvm flutter test test/core/router/app_router_test.dart`.
  Expected: PASS.

- [ ] **Step 4: Run the Flutter gate**
Expected: passes.

- [ ] **Step 5: Commit**

```bash
git add -A pubspec.yaml pubspec.lock lib test
git commit -m "chore(deps): upgrade Firebase, go_router 18, Sentry 10, PostHog 6"
```

### Task 4: UI, platform and remaining packages

Packages: `lucide_icons_flutter` (→4), `flutter_local_notifications` (→23), `timezone`, `flutter_timezone`, `workmanager` (→0.10), `permission_handler` (→13), `sign_in_with_apple` (→8), `google_sign_in`, `flutter_slidable` (→5), `wolt_modal_sheet` (→0.12), `cupertino_icons` (→2), `google_mobile_ads`, `flutter_svg`, `flutter_native_splash`, `intl`, `package_info_plus`, `shared_preferences`, `url_launcher`, `crypto`, `gap`, `flutter_animate`, `auto_size_text`, `logging`, `mocktail`, `flutter_lints`, `flutter_launcher_icons`.

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock`
- Modify: the seven Lucide users (`main_scaffold.dart`, `app_snack_bar.dart`, `ad_privacy_options_tile.dart`, `settings_screen.dart`, `profile_screen.dart`, `intro_view.dart`, `theme_selection_view.dart`)
- Modify: `lib/core/services/notification_service.dart`, `lib/core/services/timezone_sync_service.dart`, `lib/main.dart`, `lib/features/auth/data/firebase_auth_repository.dart`, `lib/features/ads/data/google_mobile_ads_gateway.dart`, `integration_test/helpers/emulator_harness.dart`
- Create: `test/core/services/notification_service_test.dart`, `test/core/services/timezone_sync_service_test.dart`
- Modify (if plugins require it): `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`

**Interfaces:**
- Consumes: Task 3 entrypoint.
- Produces: `NotificationService` and `TimezoneSyncService` with unchanged public methods.

- [ ] **Step 1: Raise the constraints** for every listed package to latest, then run `fvm flutter pub upgrade --major-versions` as a sweep.

Run: `fvm flutter pub outdated --no-dev-dependencies --no-transitive && fvm flutter pub outdated --dev-dependencies --no-transitive`
Expected: no direct dependency has Resolvable ≠ Latest, except packages recorded in the notes file.

- [ ] **Step 2: Migrate Lucide 4** icon names (renamed and removed icons per its changelog) until analyze is clean. Pick the closest visual match for any removed icon.

- [ ] **Step 3: Migrate notifications, workmanager, sign_in_with_apple and ads** per their guides until `make analyze` is clean. Apply any manifest or Info.plist additions that the guides list as required.

- [ ] **Step 4: Pin notification and background behavior (Review Focus 3).** Write tests with Mocktail fakes of the plugin classes, following `docs/testing_guide.md`:
  - `notification_service_test.dart`: scheduling a reminder calls the plugin's zoned schedule with the same id, `TZDateTime` and Android channel id as before the upgrade (read the pre-upgrade values from `git show main:lib/core/services/notification_service.dart`); cancel calls cancel with that id.
  - `timezone_sync_service_test.dart`: registering the periodic task uses the same unique name, task name and frequency as on `main`.

  If either service builds its plugin instance internally so it can't be faked, inject it through the constructor and keep the old default. Run `fvm flutter test test/core/services`.
  Expected: PASS.

- [ ] **Step 5: Run the Flutter gate**, plus `make check-test-layout` for the two new test files.
Expected: passes.

- [ ] **Step 6: Commit**

```bash
git add -A pubspec.yaml pubspec.lock lib test integration_test android ios
git commit -m "chore(deps): upgrade Lucide 4, notifications 23, workmanager 0.10 and remaining pub packages"
```

### Task 5: Flutter-side end-to-end check

**Files:**
- Modify (only if builds fail): `android/settings.gradle.kts` (AGP `8.11.1`, Kotlin `2.2.20`), `android/gradle/wrapper/gradle-wrapper.properties` (Gradle `8.14`), `android/app/build.gradle.kts`, `ios/Podfile` and `ios/Runner.xcodeproj/project.pbxproj` (deployment target `16.0`), `ios/Podfile.lock`

- [ ] **Step 1: Write the version notes.** Record in the notes file every major that was held back, with the reason. If none was, write "none".

- [ ] **Step 2: Build native (Review Focus 2)**

Run: `make setup && fvm flutter build apk --flavor staging --debug && fvm flutter build ios --flavor staging --debug --no-codesign`
Expected: both succeed. If Flutter warns that AGP, Kotlin or Gradle is below its supported minimum, or a plugin requires a higher `minSdk` or iOS target, raise exactly to the stated minimum, rerun and record the change in the notes file. Then run `cd ios && pod install` and stage `ios/Podfile.lock`. `Podfile.lock` is currently untracked; commit it only if `.gitignore` doesn't exclude it and `git log main -- ios/Podfile.lock` shows it was tracked before. Otherwise leave it out.

- [ ] **Step 3: Scaffold matrix (Review Focus 1)**

Run:

```bash
tool/verify_init.sh --yes --name blueprint_ci
tool/verify_init.sh --yes --name blueprint_ci --no-notifications --no-posthog --no-sentry --no-functions --no-apple --no-google --no-remote-config --no-ads
```

Expected: both print `OK`.

- [ ] **Step 4: Integration flow (if a simulator or emulator is available)**

Run: `make test-integration DEVICE=<id>`
Expected: PASS. If no device is available, write that in the notes file so CI's `integration.yml` is the check.

- [ ] **Step 5: Commit**

```bash
git add -A android ios docs/superpowers/plans/2026-12-10-upgrade-deps-latest.notes.md
git commit -m "chore(deps): align native build config with Flutter 3.50.2"
```

### Task 6: Cloud Functions npm packages

**Files:**
- Modify: `functions/package.json`, `functions/package-lock.json`
- Modify (if TS 7 or firebase-admin 14 require it): `functions/tsconfig.json`, `functions/src/index.ts`, `functions/test/index.test.ts`

- [ ] **Step 1: Upgrade**

Run: `cd functions && npm install firebase-admin@latest firebase-functions@latest typescript@latest vitest@latest && npm install -D @types/node@^22`
Expected: `package.json` has latest `firebase-admin` (14.x), `firebase-functions`, `typescript` (7.x), `vitest`, and `@types/node` `^22.x`. `engines.node` stays `"22"`.

- [ ] **Step 2: Build**

Run: `npm run build`
Expected: compiles. If TS 7 rejects `tsconfig.json` options, update them per the TS 7 release notes while keeping `module`/`moduleResolution` Node16 semantics. If that isn't a small change, pin `typescript@^5` (latest 5.x) and record the reason in the notes file.

- [ ] **Step 3: Unit tests**

Run: `npm test`
Expected: PASS.

- [ ] **Step 4: Emulator load (Review Focus 5)**

Run: `make test-firebase` from the repo root.
Expected: PASS, with no "Failed to load function definition" in the emulator log. This proves the emitted `lib/` JS loads under Node 22.

- [ ] **Step 5: Commit**

```bash
git add functions/package.json functions/package-lock.json functions/tsconfig.json functions/src functions/test
git commit -m "chore(deps): upgrade firebase-admin 14, TypeScript 7 and vitest in functions"
```

### Task 7: firebase_tests npm packages

**Files:**
- Modify: `firebase_tests/package.json`, `firebase_tests/package-lock.json`
- Modify (only if needed): `firebase_tests/*.test.ts`, `firebase_tests/vitest.config.ts`

- [ ] **Step 1: Upgrade**

Run: `cd firebase_tests && npm install -D @firebase/rules-unit-testing@latest firebase@latest vitest@latest`
Expected: latest versions written to `package.json`.

- [ ] **Step 2: Verify**

Run: `make test-firebase`
Expected: PASS.

- [ ] **Step 3: Commit**

```bash
git add firebase_tests/package.json firebase_tests/package-lock.json firebase_tests
git commit -m "chore(deps): upgrade firebase_tests dependencies"
```

### Task 8: GitHub Actions, CI tooling and Dependabot config

**Files:**
- Modify: `.github/workflows/ci.yml`, `.github/workflows/integration.yml`, `.github/workflows/blueprint.yml`, `.github/workflows/release.yml`
- Modify: `.github/dependabot.yml`
- Modify (if the pin appears there): `Makefile`, `docs/setup.md`

- [ ] **Step 1: Bump actions** to `actions/checkout@v7`, `actions/cache@v6`, `actions/setup-node@v7`, `actions/setup-java@v5` and `googleapis/release-please-action@v5`. Check that `subosito/flutter-action` and `reactivecircus/android-emulator-runner` are on their latest major (`git ls-remote --tags` on each repo).

Read each bumped action's release notes for removed or renamed inputs used in our workflows. For example, check `release-please-action` v5 against the `config-file`/`manifest-file`/`token` inputs in `release.yml`, and adjust as needed.

- [ ] **Step 2: Bump the Firebase CLI pin.** Replace `firebase-tools@15.13.0` with the version from `npm view firebase-tools version` everywhere it appears (`grep -rn "firebase-tools@" .github Makefile docs`). Rerun `make test-firebase` with that CLI installed globally.
Expected: PASS.

- [ ] **Step 3: Stop the @types/node major PRs.** In `.github/dependabot.yml`, add the following to the `/functions` and `/firebase_tests` npm entries:

```yaml
    ignore:
      - dependency-name: "@types/node"
        update-types: ["version-update:semver-major"]
```

Add a one-line comment above the first one: `# @types/node tracks the Node 22 runtime in engines.`

- [ ] **Step 4: Validate the YAML**

Run: `ruby -ryaml -e 'Dir[".github/**/*.yml"].each { |f| YAML.load_file(f) }; puts "ok"'`
Expected: `ok`. Also run `grep -rn "@v4\b" .github/workflows`.
Expected: no matches, other than actions whose latest major is v4.

- [ ] **Step 5: Commit**

```bash
git add .github Makefile docs/setup.md
git commit -m "chore(deps): upgrade GitHub Actions and Firebase CLI pin"
```

### Task 9: Open the PR and retire Dependabot PRs

`gh` is not installed on this machine. Either ask the user to run `! brew install gh && gh auth login`, or give them the compare URL.

- [ ] **Step 1: Final full check**

Run: `make release-preflight && make test-firebase && git status --short`
Expected: everything passes and the working tree is clean, except the untracked `ios/Podfile.lock` if it stayed untracked.

- [ ] **Step 2: Push and open the PR.** Ask the user before pushing.

Title: `feat(deps): upgrade to Flutter 3.50.2 and latest dependencies`. The body includes:
  - the new minimum Flutter, 3.50.2, with `fvm use 3.50.2` for existing apps;
  - a table of the majors adopted;
  - the held-back list from the notes file;
  - native config changes from Task 5;
  - "Supersedes" followed by the 10 Dependabot branch names.

Expected: CI, Blueprint (all 5 matrix legs) and Integration go green.

- [ ] **Step 3: After the user squash-merges,** Dependabot closes PRs whose updates are already on `main` on its next run. For any still open, comment `@dependabot close`. On the `@types/node` PR, comment `@dependabot ignore this major version`. Then confirm release-please opened "Release blueprint v1.6.0".
