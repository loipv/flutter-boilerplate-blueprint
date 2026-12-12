# AdMob App ID from the env file Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Android and iOS read the AdMob App ID from `.env.<flavor>` (else `.env`) at build time instead of hardcoded native config.

**Architecture:** Gradle reads the env file while configuring each flavor and sets the `admobAppId` manifest placeholder. A new Xcode Run Script phase reads the env file and patches `GADApplicationIdentifier` in the built `Info.plist`. The release guard reads both IDs from the env file. Blank or missing means Google's sample App ID.

**Tech Stack:** Kotlin Gradle DSL, Xcode build phase (`/bin/sh`, PlistBuddy), Dart scripts (`scripts/`, `tool/`), flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-12-admob-app-id-env-design.md`

## Global Constraints

- Env keys: `ADMOB_APP_ID_ANDROID`, `ADMOB_APP_ID_IOS`.
- Google sample App IDs: Android `ca-app-pub-3940256099942544~3347511713`, iOS `ca-app-pub-3940256099942544~1458002511`.
- File rule everywhere: `.env.<flavor>` if it exists, else `.env`; if the first existing file lacks the key, use the sample ID (do not fall through to `.env`). Same rule as the Makefile `dart_defines`. Each copy carries a one-line comment naming the other copies (Makefile `dart_defines`, `android/app/build.gradle.kts`, the "Set AdMob App ID" phase in `project.pbxproj`, `scripts/check_ads_config.dart`).
- Env line parsing: skip blank lines and `#` comments; key and value split at the first `=`, both trimmed (including `\r`); last occurrence wins. No quote stripping.
- Ads-only code stays inside `BEGIN_ADS` / `END_ADS` markers (`// ` in Kotlin, `# ` in env files, `<!-- -->` in Markdown/plist).
- Conventional commit messages; do not edit `CHANGELOG.md` or version lines.
- After Dart changes: `dart format .` then `make analyze`.
- Only the staging Firebase config is present locally, so native build checks use the staging flavor.

## Review Focus

1. Env file present but key missing or blank → sample ID, build succeeds; guard fails for production. (Task 1 tests, Task 2/3 verify steps)
2. Env file saved with CRLF or trailing spaces → ID trimmed, no `\r` in the manifest or plist. (Task 2/3 verify steps)
3. No env file at all (fresh clone) → both platforms build with the sample ID. (Task 2/3 verify steps)
4. Editing the env value and rebuilding without `clean` picks up the new value (Gradle configuration cache, incremental Xcode build). (Task 2/3 verify steps)
5. `.env.staging` and `.env.production` hold different IDs → each flavor gets its own, never the other's. (Task 2/3 verify steps; Task 1 test for the guard reading only the production file)

---

### Task 1: Release guard reads App IDs from the env file

**Files:**
- Modify: `scripts/check_ads_config.dart`
- Test: `test/scripts/check_ads_config_test.dart`
- Modify: `.env.staging.example`, `.env.production.example`, `docs/setup.md` (env list ~line 145), `docs/release_guide.md` (~line 531), `docs/ads_setup.md` ("Release guard" section only)

**Interfaces:**
- Produces: `List<Finding> checkAdsConfig({required Map<String, String> env})` — App IDs come from `env['ADMOB_APP_ID_ANDROID']` / `env['ADMOB_APP_ID_IOS']`. `gradleAppId` and `pbxprojProductionAppIds` are deleted. `parseEnv`, `pickEnvFile`, `Finding`, `Severity` unchanged.

- [ ] **Step 1: Rewrite the tests for the new signature**

`_liveEnv` adds `'ADMOB_APP_ID_ANDROID': _liveAndroid, 'ADMOB_APP_ID_IOS': _liveIos`; `_check(env)` calls `checkAdsConfig(env: env)`. Delete the `gradleAppId` and `pbxprojProductionAppIds` groups. Keep all unit-ID tests. App ID tests:

```dart
test('Given a sample Android App ID, When checked, Then an Android error', () {
  final f = _errors(_check(_liveEnv({'ADMOB_APP_ID_ANDROID': _sampleAndroid}))).toList();
  expect(f, hasLength(1));
  expect(f.single.message, contains('ADMOB_APP_ID_ANDROID'));
});
// Same for iOS with _sampleIos → message contains 'ADMOB_APP_ID_IOS'.
test('Given a blank Android App ID, When checked, Then an Android error', ...);   // value ''
test('Given no iOS App ID key, When checked, Then an iOS error', ...);           // key removed from map
test('Given only ADS_ENABLED=true, When checked, Then 2 errors and 10 warnings', () {
  final f = _check({'ADS_ENABLED': 'true'});
  expect(_errors(f), hasLength(2));
  expect(_warnings(f), hasLength(10));
});
test('Given ADS_ENABLED=false and sample App IDs, When checked, Then no findings', ...);
```

- [ ] **Step 2: Run and see it fail**

Run: `fvm flutter test test/scripts/check_ads_config_test.dart`
Expected: compile error (`androidAppId` / `iosAppIds` required, or `gradleAppId` undefined).

- [ ] **Step 3: Implement**

In `checkAdsConfig`, for each platform: blank or missing → error `'ADMOB_APP_ID_<P> is blank in the env file; production would ship Google's sample App ID.'`; starts with `_googleSamplePrefix` → error `"ADMOB_APP_ID_<P> is Google's sample App ID (<id>)."`. `main()` no longer reads `build.gradle.kts` / `project.pbxproj` (drop the "Run this from the project root" check). Add the file-rule comment above `pickEnvFile`.

- [ ] **Step 4: Run and see it pass**

Run: `fvm flutter test test/scripts/check_ads_config_test.dart`
Expected: all pass.

- [ ] **Step 5: Env examples and docs**

- Both `.env.*.example`, inside the `ADS` block before the unit IDs:
  ```bash
  # App IDs (ca-app-pub-...~...). Read by the native build of this flavor.
  # Blank = Google's sample App ID.
  ADMOB_APP_ID_ANDROID=
  ADMOB_APP_ID_IOS=
  ```
- `docs/setup.md`: add both keys after `ADS_ENABLED=`.
- `docs/release_guide.md:531`: `[ ] Real production App IDs set in .env.production (ADMOB_APP_ID_ANDROID, ADMOB_APP_ID_IOS)`.
- `docs/ads_setup.md` "Release guard": it reads the App IDs from the same env file (drop "plus the App IDs in `build.gradle.kts` and `project.pbxproj`"); table row "The production App ID is missing" becomes "A production App ID is blank".

- [ ] **Step 6: Format, analyze, commit**

Run: `dart format scripts test/scripts && make analyze` — Expected: no issues.

```bash
git add scripts/check_ads_config.dart test/scripts/check_ads_config_test.dart .env.staging.example .env.production.example docs/setup.md docs/release_guide.md docs/ads_setup.md
git commit -m "feat(ads): release guard reads the AdMob App IDs from the env file"
```

---

### Task 2: Android reads the App ID from the env file

**Files:**
- Modify: `android/app/build.gradle.kts`
- Modify: `docs/ads_setup.md` ("App IDs" section: intro + Android paragraph)

**Interfaces:**
- Produces: `manifestPlaceholders["admobAppId"]` per flavor (consumed by the existing `AndroidManifest.xml` meta-data; unchanged).

- [ ] **Step 1: Implement**

Inside one `// BEGIN_ADS` / `// END_ADS` block above `android {`: a top-level `fun admobAppId(flavor: String): String` that resolves `rootProject.file("../.env.$flavor")`, else `rootProject.file("../.env")`, reads it via `providers.fileContents(layout.projectDirectory.file(...)).asText.orNull` (so the configuration cache tracks the file), parses per the Global Constraints, and returns `ADMOB_APP_ID_ANDROID` or the Android sample ID when blank/missing. Each flavor's placeholder line becomes `manifestPlaceholders["admobAppId"] = admobAppId("staging")` / `("production")`, still inside its own markers. File-rule comment on the helper.

- [ ] **Step 2: Verify (Review Focus 1–5)** — staging flavor; after each build:
  `find build/app/intermediates -path '*stagingDebug*' -name AndroidManifest.xml | xargs grep -h -A1 'ads.APPLICATION_ID' | grep -o 'ca-app-pub[^"]*' | sort -u | od -c | tail -3`
  1. No `.env.staging`, no `.env`: `fvm flutter build apk --flavor staging --debug` → `ca-app-pub-3940256099942544~3347511713`.
  2. `.env.staging` with `ADMOB_APP_ID_ANDROID=ca-app-pub-1111111111111111~2222222222  \r` (CRLF, trailing spaces) → that ID, no `\r` in `od` output.
  3. Change it to `~3333333333`, rebuild without clean → new ID.
  4. `.env.staging` without the key, `.env` with a value → sample ID (no fallthrough).
  5. `.env.production` with a different ID while `.env.staging` has its own → staging build shows staging's ID.
  Remove the temporary env files afterwards (they are gitignored; leave any pre-existing ones as they were).

- [ ] **Step 3: Docs**

`docs/ads_setup.md` "App IDs": App IDs go in `.env.<flavor>` as `ADMOB_APP_ID_ANDROID` / `ADMOB_APP_ID_IOS`, read by the native build (`.env.<flavor>`, else `.env`); blank = Google's sample ID; staging can stay blank. Replace "It is not secret and lives in native config, not in `.env`" and the Android paragraph (Gradle sets the `admobAppId` placeholder from the env file). Leave the iOS paragraph for Task 3.

- [ ] **Step 4: Commit**

```bash
git add android/app/build.gradle.kts docs/ads_setup.md
git commit -m "feat(ads): read the Android AdMob App ID from the env file"
```

---

### Task 3: iOS reads the App ID from the env file; init removes the new phase

**Files:**
- Modify: `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner/Info.plist`
- Modify: `tool/src/plan.dart`, `tool/verify_init.sh`
- Test: `test/tool/plan_test.dart`
- Modify: `docs/ads_setup.md` ("App IDs" iOS paragraph)

**Interfaces:**
- Produces: pbxproj object `A0D31F0E2F5C4B7A00ADB0B1 /* Set AdMob App ID */` (PBXShellScriptBuildPhase), listed in the Runner target `buildPhases` right after `025FBB752F4BF4CD00C4ECE1 /* Copy GoogleService-Info.plist */`.
- Produces: `String dropAdmobPhase(String text)` in `tool/src/plan.dart`, replacing `dropAdmobAppId`; called at the same place (`path == pbxprojPath && disabled.contains(Feature.ads)`).

- [ ] **Step 1: Write the failing test**

Replace the `dropAdmobAppId` group with `dropAdmobPhase`:

```dart
test('Given the AdMob phase and its buildPhases entry, When dropped, Then both go and the rest stays', () {
  const input =
      '\t\t\t\t025FBB752F4BF4CD00C4ECE1 /* Copy GoogleService-Info.plist */,\n'
      '\t\t\t\tA0D31F0E2F5C4B7A00ADB0B1 /* Set AdMob App ID */,\n'
      '\t\t\t\t9705A1C41CF9048500538489 /* Embed Frameworks */,\n'
      '\t\tA0D31F0E2F5C4B7A00ADB0B1 /* Set AdMob App ID */ = {\n'
      '\t\t\tisa = PBXShellScriptBuildPhase;\n'
      '\t\t\tshellScript = "x\\ny\\n";\n'
      '\t\t};\n'
      '\t\t3B06AD1E1E4923F5004D2608 /* Thin Binary */ = {\n';
  expect(dropAdmobPhase(input),
      '\t\t\t\t025FBB752F4BF4CD00C4ECE1 /* Copy GoogleService-Info.plist */,\n'
      '\t\t\t\t9705A1C41CF9048500538489 /* Embed Frameworks */,\n'
      '\t\t3B06AD1E1E4923F5004D2608 /* Thin Binary */ = {\n');
});
test('Given no AdMob phase, When dropped, Then text is unchanged', () {
  expect(dropAdmobPhase('a = b;\n'), 'a = b;\n');
});
```

- [ ] **Step 2: Run and see it fail**

Run: `fvm flutter test test/tool/plan_test.dart` — Expected: `dropAdmobPhase` undefined.

- [ ] **Step 3: Implement `dropAdmobPhase`**

Two `RegExp` removals keyed on `A0D31F0E2F5C4B7A00ADB0B1`: the list line `^[ \t]*<ID> /\* Set AdMob App ID \*/,\r?\n`, and the object block from `^\t\t<ID> /\* Set AdMob App ID \*/ = \{` through the first following `^\t\t\};\r?\n` (non-greedy, `dotAll`). Doc comment: the pbxproj cannot hold markers because Xcode rewrites it.

- [ ] **Step 4: Run and see it pass**

Run: `fvm flutter test test/tool/` — Expected: all pass (including `manifest_test.dart`).

- [ ] **Step 5: Native change**

- `Info.plist`: `<string>$(ADMOB_APP_ID)</string>` → `<string>ca-app-pub-3940256099942544~1458002511</string>` (stays inside `BEGIN_ADS`).
- `project.pbxproj`: delete all nine `ADMOB_APP_ID = ...;` lines; add the phase object (in the PBXShellScriptBuildPhase section, after the Copy GoogleService-Info phase, same shape: `alwaysOutOfDate = 1`, `shellPath = /bin/sh`, `name = "Set AdMob App ID"`) and its `buildPhases` entry. Script, with the file-rule comment:
  - flavor = `staging` if `${CONFIGURATION}` matches `*staging*`, else `production` (same rule as the Copy GoogleService-Info phase);
  - env file = `${SRCROOT}/../.env.${flavor}` if it exists, else `${SRCROOT}/../.env`, else none;
  - value = last `ADMOB_APP_ID_IOS=` line (leading/trailing whitespace around key allowed), text after the first `=`, with spaces, tabs and `\r` stripped;
  - if non-empty: `/usr/libexec/PlistBuddy -c "Set :GADApplicationIdentifier ${value}" "${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app/Info.plist"`; otherwise leave the sample ID.
- `tool/verify_init.sh`: the two `ADMOB_APP_ID` greps check `Set AdMob App ID` instead (`--no-ads`: absent; otherwise present).

- [ ] **Step 6: Verify (Review Focus 1–5)** — staging flavor; after each build:
  `/usr/libexec/PlistBuddy -c "Print :GADApplicationIdentifier" build/ios/iphonesimulator/Runner.app/Info.plist | od -c | tail -3`
  Build: `fvm flutter build ios --flavor staging --debug --simulator`. Same five cases as Task 2 step 2 with `ADMOB_APP_ID_IOS` and the iOS sample `ca-app-pub-3940256099942544~1458002511`. Remove temporary env files afterwards. Also confirm the pbxproj still opens: `xcodebuild -list -project ios/Runner.xcodeproj` succeeds.

- [ ] **Step 7: Docs**

`docs/ads_setup.md` iOS paragraph: the "Set AdMob App ID" build phase writes `ADMOB_APP_ID_IOS` into the built `Info.plist`; `Info.plist` holds the sample ID as the default. Drop the nine-configurations instructions. "Both default to Google's sample App IDs" sentence: blank env values mean the sample IDs.

- [ ] **Step 8: Format, analyze, commit**

Run: `dart format tool test/tool && make analyze` — Expected: no issues.

```bash
git add ios/Runner.xcodeproj/project.pbxproj ios/Runner/Info.plist tool/src/plan.dart tool/verify_init.sh test/tool/plan_test.dart docs/ads_setup.md
git commit -m "feat(ads): read the iOS AdMob App ID from the env file"
```

---

### Task 4: Whole-repo checks

- [ ] **Step 1:** `make release-preflight` — Expected: passes (format, analyze, l10n, layout, coverage). With no `.env.production` the ads guard prints its skip message.
- [ ] **Step 2:** `make check-ads-config` with a temporary `.env.production` containing `ADS_ENABLED=true` and blank App IDs → exits 1 naming both keys; with live-looking IDs and unit IDs → exits 0. Remove the file.
- [ ] **Step 3:** `grep -rn "ADMOB_APP_ID\b\|build.gradle.kts.*App ID\|ADMOB_APP_ID in Xcode" docs README.md AGENTS.md tool scripts` → no stale references to the old setup.
