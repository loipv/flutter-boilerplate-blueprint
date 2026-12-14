#!/usr/bin/env bash
# End-to-end check for tool/init.dart.
#
# Usage (from the repository root): tool/verify_init.sh [init flags...]
#
# Copies the working tree (tracked and untracked, not ignored) to a temporary
# directory, runs init there with the given flags, checks the result, then runs
# `make setup analyze check-test-layout coverage`. Prints `OK` on success and
# deletes the temporary directory (set VERIFY_KEEP=1 to keep it); any failed
# check exits non-zero and keeps the directory for inspection.
set -euo pipefail

fail() {
  echo "FAIL: $*" >&2
  [ -z "${dir:-}" ] || echo "Kept for inspection: $dir" >&2
  exit 1
}

[ -f tool/init.dart ] || fail "run this from the repository root (tool/init.dart not found)"

if command -v fvm >/dev/null 2>&1; then
  DART=(fvm dart)
else
  DART=(dart)
fi

dir="$(mktemp -d)"
echo "Copying working tree to $dir"
rsync -a --files-from=<(git ls-files -co --exclude-standard) ./ "$dir/"

cd "$dir"
echo "Running: ${DART[*]} tool/init.dart $*"
"${DART[@]}" tool/init.dart "$@" || fail "init exited with $?"

for path in tool scaffold.sh CHANGELOG.md LICENSE docs/superpowers docs/repo-assets test/tool .github/workflows/blueprint.yml \
  .github/dependabot.yml .github/workflows/release.yml release-please-config.json .release-please-manifest.json; do
  [ ! -e "$path" ] || fail "$path still exists"
done
# grep exits 1 for no match; 2 means it could not read something.
status=0
leftover="$(grep -rIl 'x-release-please' . --exclude-dir=.git)" || status=$?
case "$status" in
  0) fail "release-please markers left in the app: $leftover" ;;
  1) ;;
  *) fail "grep for release-please markers failed (exit $status)" ;;
esac
for path in .git .env.staging .env.production BLUEPRINT_VERSION.md .github/workflows/ci.yml .github/workflows/integration.yml; do
  [ -e "$path" ] || fail "$path is missing"
done

kotlin=android/app/src/main/kotlin
activities="$(find "$kotlin" -name MainActivity.kt -type f)"
count="$(printf '%s\n' "$activities" | grep -c . || true)"
[ "$count" -eq 1 ] || fail "expected exactly one MainActivity.kt under $kotlin, found $count"
empty="$(find "$kotlin" -type d -empty)"
[ -z "$empty" ] || fail "empty directories under $kotlin: $empty"
echo "MainActivity: $activities"

gradle=android/app/build.gradle.kts
pbxproj=ios/Runner.xcodeproj/project.pbxproj
if [[ " $* " == *" --shared-app-id "* ]]; then
  ! grep -q 'applicationIdSuffix' "$gradle" || fail "$gradle still has applicationIdSuffix"
  ! grep -q 'PRODUCT_BUNDLE_IDENTIFIER = .*\.staging;' "$pbxproj" || fail "$pbxproj still has a .staging bundle id"
  echo "App id: shared by staging and production"
else
  grep -q 'applicationIdSuffix = ".staging"' "$gradle" || fail "$gradle lost applicationIdSuffix"
  grep -q 'PRODUCT_BUNDLE_IDENTIFIER = .*\.staging;' "$pbxproj" || fail "$pbxproj lost the .staging bundle id"
  echo "App id: staging uses the .staging suffix"
fi

if [[ " $* " == *" --no-ads "* ]]; then
  ! grep -q 'Set AdMob App ID' "$pbxproj" || fail "$pbxproj still has the Set AdMob App ID phase"
  ! grep -q 'google_mobile_ads' pubspec.yaml || fail "pubspec.yaml still has google_mobile_ads"
  [ ! -e lib/features/ads ] || fail "lib/features/ads still exists"
  echo "Ads: removed"
else
  grep -q 'Set AdMob App ID' "$pbxproj" || fail "$pbxproj lost the Set AdMob App ID phase"
  grep -q 'google_mobile_ads' pubspec.yaml || fail "pubspec.yaml lost google_mobile_ads"
  [ -e lib/features/ads ] || fail "lib/features/ads is missing"
  echo "Ads: kept"
fi

if [[ " $* " == *" --no-crashlytics "* ]]; then
  ! grep -q 'Upload Crashlytics Symbols' "$pbxproj" || fail "$pbxproj still has the Upload Crashlytics Symbols phase"
  ! grep -q 'firebase_crashlytics' pubspec.yaml || fail "pubspec.yaml still has firebase_crashlytics"
  echo "Crashlytics: removed"
else
  grep -q 'Upload Crashlytics Symbols' "$pbxproj" || fail "$pbxproj lost the Upload Crashlytics Symbols phase"
  grep -q 'firebase_crashlytics' pubspec.yaml || fail "pubspec.yaml lost firebase_crashlytics"
  echo "Crashlytics: kept"
fi

manifest=android/app/src/main/AndroidManifest.xml
if [[ " $* " == *" --no-firebase-analytics "* ]]; then
  ! grep -q 'firebase_analytics' pubspec.yaml || fail "pubspec.yaml still has firebase_analytics"
  if [[ " $* " == *" --no-ads "* ]]; then
    ! grep -q 'AD_ID' "$manifest" || fail "$manifest still mentions AD_ID"
  fi
  echo "Firebase Analytics: removed"
else
  grep -q 'firebase_analytics' pubspec.yaml || fail "pubspec.yaml lost firebase_analytics"
  if [[ " $* " == *" --no-ads "* ]]; then
    grep -q 'AD_ID" tools:node="remove"' "$manifest" || fail "$manifest does not remove AD_ID"
  fi
  echo "Firebase Analytics: kept"
fi

for name in notifications ads apple google anon; do
  if [[ " $* " == *" --no-$name "* ]]; then
    ! grep -qE "\"@?$name([A-Z][^\"]*)?\":" lib/l10n/*.arb || fail "lib/l10n/*.arb still has $name keys"
    echo "ARB: $name keys removed"
  fi
done

# Marker removal must leave Dart that `dart format` would not rewrite.
dart_dirs=()
for d in lib test integration_test; do [ -d "$d" ] && dart_dirs+=("$d"); done
"${DART[@]}" format --output=none --set-exit-if-changed "${dart_dirs[@]}" ||
  fail "init left unformatted Dart files"

make setup analyze check-test-layout coverage || fail "make setup analyze check-test-layout coverage"

if [ -n "${VERIFY_KEEP:-}" ]; then
  echo "OK: $dir"
else
  cd /
  rm -rf "$dir"
  echo "OK"
fi
