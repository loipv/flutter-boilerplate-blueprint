# Upgrade notes — source for the PR description

## Held-back majors

None. Every direct pub, `functions/` and `firebase_tests/` dependency is on its latest version, except `@types/node`, which stays on `^22` by design (it tracks the Node 22 runtime).

## New minimums for generated apps

- Flutter 3.50.2 (Dart 3.14). Existing apps: `fvm use 3.50.2`.
- `package:flutter/material.dart` is deprecated since Flutter 3.47: imports now use `package:material_ui/material_ui.dart`. In existing apps, add `material_ui` (and `cupertino_ui` if you use Cupertino widgets) to `pubspec.yaml`, then run `dart fix --apply`.
- Dart SDK constraint `^3.14.0`. Dart 3.14 private named parameters (`required this._field`) now satisfy `prefer_initializing_formals`, and the 3.14 formatter style reflows method chains: run `dart fix --apply` and `dart format` once in existing apps.
- `tool/init.dart` now runs `dart format` on the generated app, so renaming and marker removal leave nothing for the first `make release-preflight` to rewrite.
- Android: AGP 9.3.1, Kotlin Gradle plugin 2.4.20, Gradle 9.5.0, compileSdk 37 (flutter_local_notifications 23, permission_handler 13). `minSdk` stays at Flutter's default (24): sentry_flutter 10.4+ lowered its floor back from 26 to 24.
- iOS: Sentry 10 and PostHog 6 ship through Swift Package Manager only; Flutter 3.50 enables SPM by default. posthog_flutter 6 (posthog-ios 4) needs Xcode 26.

## Behavior notes

- PostHog 6 sends events to `/i/v1/analytics/events` instead of `/batch/`. A reverse proxy behind `POSTHOG_HOST` must forward the new path.
- Sentry 10 defaults to streaming traces. The app uses no transaction APIs, so nothing changes in code; set `options.traceLifecycle = SentryTraceLifecycle.static` to get the old transaction view. With tracing on (`tracesSampleRate`), app start is reported as a standalone `app.start` transaction, and native failed-request capture is now opt-in.
- firebase-admin 14 drops the namespaced API; `functions/src/index.ts` uses `firebase-admin/app` and `firebase-admin/firestore`.

## Native config changes

- `android/settings.gradle.kts`: AGP 8.11.1 → 9.3.1, Kotlin plugin 2.2.20 → 2.4.20 (Flutter 3.50 template values).
- `android/gradle/wrapper/gradle-wrapper.properties`: Gradle 8.14 → 9.5.0.
- `android/gradle.properties`: `android.newDsl=false`, `android.builtInKotlin=false` (Flutter 3.50 template flags).
- `android/app/build.gradle.kts`: drop `kotlin-android` plugin and `kotlinOptions` for `kotlin { compilerOptions { jvmTarget = JVM_17 } }`; `buildFeatures { resValues = true }` (AGP 9 turns it off; flavors set `app_name` with it); `compileSdk = maxOf(flutter.compileSdkVersion, 37)`.
- Verified: `fvm flutter build apk --flavor staging --debug` builds.
- iOS: Flutter 3.50 moved every iOS plugin to Swift Package Manager. `ios/Runner.xcodeproj/project.pbxproj` gains `FlutterGeneratedPluginSwiftPackage`; `pod install` drops the now-empty `[CP] Embed Pods Frameworks` / `[CP] Copy Pods Resources` phases. The `staging`, `production` and `Runner` schemes gain the "Run Prepare Flutter Framework Script" pre-action.
- The Podfile stays (flavor configuration mapping); Flutter prints a note that it could be removed. Removing CocoaPods entirely is left for a follow-up.
- Verified: `fvm flutter build ios --flavor staging --debug --no-codesign` builds.

## Integration flow

`make test-integration` on an iOS 27.2 simulator (iPhone 16 Pro Max): 3/3 pass.

Firebase iOS SDK 13 aborts at startup on a malformed API key (it must be 39 url-safe characters starting with `A`). The placeholder key `demo` in `scripts/integration_stubs.sh` and `integration_test/helpers/emulator_harness.dart` crashed the app before any test ran. Both now use `AIzaSy-demo-emulator-only-placeholder00`, and the stub script rewrites an earlier stub (one naming `demo-test`), so machines with the old stub pick up the new key. The Android emulator flow runs in CI (`integration.yml`, manual).
