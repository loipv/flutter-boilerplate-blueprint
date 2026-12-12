# AdMob App ID from the env file

## Intent

The AdMob App IDs (Android, iOS) are hardcoded in `android/app/build.gradle.kts` and in nine build configurations of `ios/Runner.xcodeproj/project.pbxproj`. Move them into `.env.<flavor>` next to the ad unit IDs, so an app made from the blueprint changes App IDs by editing the env file and rebuilding, without touching native projects.

## Goals

- `ADMOB_APP_ID_ANDROID` and `ADMOB_APP_ID_IOS` in `.env.staging` / `.env.production` (and `.env` fallback).
- Correct value however the build is started: `make`, `fvm flutter run`, Android Studio, Xcode (including Organizer archive).
- Blank or missing value: Google's sample App ID, so staging and a fresh clone still build and launch (the AdMob SDK crashes at launch without an App ID).

## Non-goals

- No change to ad unit IDs, the Dart side, or the Makefile `dart_defines`.
- No quoting or variable expansion in env values (same as the Makefile today).

## Anti-goals

- A production build that silently ships the sample App ID: the release guard must still fail on it.

## Approaches

- **A. Native reads Flutter's `--dart-define` values** (Gradle `dart-defines` property, iOS `DART_DEFINES` in `Generated.xcconfig`). One env-file rule (the Makefile), but builds not started by `make` get no value, and an Xcode archive reuses the defines of the last `flutter` command (e.g. staging's).
- **B. Native reads the env file directly.** Picked: correct for every way of building. Cost: the "`.env.<flavor>`, else `.env`" rule exists in the Makefile, Gradle, the Xcode script and the release guard; each copy is one line with a comment pointing to the others.

## Design (B)

- **Env files**: add both keys inside the `ADS` block of `.env.staging.example` and `.env.production.example`, blank, with a comment: blank = Google sample App ID.
- **Android** (`build.gradle.kts`, inside `ADS` markers): a helper reads `../.env.<flavor>` from the project root, else `../.env`, parses `KEY=VALUE` lines (`#` comments and blank lines skipped, value after the first `=`, trimmed), and each flavor sets `manifestPlaceholders["admobAppId"]` to `ADMOB_APP_ID_ANDROID` or the sample ID. Read the file through Gradle providers so a change re-runs configuration (configuration cache).
- **iOS**:
  - `Info.plist` `GADApplicationIdentifier` holds the sample ID literally instead of `$(ADMOB_APP_ID)`.
  - Remove the `ADMOB_APP_ID` build setting from all configurations.
  - New Run Script phase "Set AdMob App ID", after "Copy GoogleService-Info.plist": flavor from `CONFIGURATION` (`*staging*` → staging, else production, same rule as the existing script), reads `${SRCROOT}/../.env.<flavor>`, else `../.env`, and if `ADMOB_APP_ID_IOS` is non-empty sets `GADApplicationIdentifier` in the built `Info.plist` with PlistBuddy.
- **Release guard** (`scripts/check_ads_config.dart`): read both App IDs from the env file it already picks. Missing/blank → fail ("production App ID is missing"); Google sample prefix → fail. Drop `gradleAppId` / `pbxprojProductionAppIds`. Update `test/scripts/check_ads_config_test.dart`.
- **Init `--no-ads`**: env keys, Gradle and Info.plist go with the existing `ADS` markers. The pbxproj cannot hold markers: replace `dropAdmobAppId` with removal of the "Set AdMob App ID" phase (its object block and its entry in the Runner `buildPhases`, matched by its fixed ID). Update `test/tool/plan_test.dart` and `tool/verify_init.sh`.
- **Docs**: rewrite "App IDs" in `docs/ads_setup.md` (App IDs now live in the env file; blank = sample ID) and the release guard table; touch `docs/setup.md` only if it lists the env keys.

## Left to the builder

- The exact Gradle helper shape and the fixed pbxproj object ID.
- Whether the Run Script declares the env files as input paths (nice for incremental builds; the existing phase does not).
