# Google AdMob Setup

Ads are an optional init feature. This guide covers going from Google's test ads to real ones. Everything lives in `lib/features/ads/`. Google's own docs: [AdMob Help](https://support.google.com/admob).

Until you finish this guide, the app serves Google's test ads only. `make check-ads-config` blocks a production release that still uses test or sample IDs.

---

## AdMob account and apps

1. Sign in at [admob.google.com](https://admob.google.com) and accept the terms.
2. Add the app twice: once for Android, once for iOS. Use the real package name and bundle id.
3. Staging does not need its own AdMob app. Staging builds always show Google's test ads.
4. Under each app, create the ad units you need: banner, interstitial, rewarded, app open. Skip the formats you will not show.

---

## App IDs

An App ID looks like `ca-app-pub-1234567890123456~1234567890`. Set it in the env file of each flavor, next to the ad unit IDs:

```bash
ADMOB_APP_ID_ANDROID=ca-app-pub-...~...
ADMOB_APP_ID_IOS=ca-app-pub-...~...
```

The native build reads `.env.<flavor>`, or `.env` when that file does not exist, so changing an App ID is an env edit and a rebuild. A blank or missing value means Google's sample App ID. Staging can stay blank.

**Android.** `android/app/build.gradle.kts` reads `ADMOB_APP_ID_ANDROID` for each flavor into the `admobAppId` manifest placeholder. It feeds the `com.google.android.gms.ads.APPLICATION_ID` meta-data in `AndroidManifest.xml`.

**iOS.** The Runner build phase "Set AdMob App ID" writes `ADMOB_APP_ID_IOS` into `GADApplicationIdentifier` of the built `Info.plist`. The flavor is the suffix of the build configuration name (`Release-staging` reads `.env.staging`); a configuration without one (`Debug`, `Release`, `Profile`) reads `.env.production`. `Info.plist` itself holds Google's sample App ID as the default.

Set at least the production App IDs. The release guard fails while `.env.production` has a blank or sample App ID. A production release build started without `make` (Xcode Organizer, CI) skips the guard, so when `ADS_ENABLED=true` and the App ID is blank, the build itself prints a warning that it ships the sample ID.

`Info.plist` also holds `SKAdNetworkItems`, a 50-entry snapshot of Google's list. Refresh it from the "SKAdNetwork" step of Google's [iOS quick start](https://developers.google.com/admob/ios/quick-start) before each release.

---

## Ad unit IDs

Ad unit IDs go in `.env.production`:

```bash
ADS_ENABLED=true
ADMOB_BANNER_ANDROID=ca-app-pub-.../...
ADMOB_BANNER_IOS=ca-app-pub-.../...
ADMOB_INTERSTITIAL_ANDROID=
ADMOB_INTERSTITIAL_IOS=
ADMOB_REWARDED_ANDROID=
ADMOB_REWARDED_IOS=
ADMOB_APP_OPEN_ANDROID=
ADMOB_APP_OPEN_IOS=
```

- Only production release builds read these. Staging and every non-release build always use Google's test unit IDs.
- A blank ID turns that format off on that platform.
- Never click your own real ads. Use test ads in development.

---

## Consent: GDPR message and IDFA explainer

The app asks for consent through Google's User Messaging Platform (UMP) before it initializes the SDK.

1. In AdMob: Privacy & messaging. Create a GDPR message (EEA, UK, Switzerland) and publish it for both apps.
2. For iOS, also create an IDFA explainer message. It runs before Apple's App Tracking Transparency prompt.
3. Add a "Privacy options entry point" to the GDPR message. Without it the Settings "Privacy options" tile never shows.
4. `NSUserTrackingUsageDescription` in `Info.plist` is the text of Apple's tracking prompt. Rewrite it for your app.

Users in the EEA can reopen the form from Settings, Privacy options. When `adFreeProvider` is true, the consent form is never shown.

---

## app-ads.txt

`app-ads.txt` proves you own the app and lets advertisers buy it.

1. Publish the developer website URL in the App Store and Play Store listings.
2. In AdMob, open the app's `app-ads.txt` page and copy the line it gives you.
3. Host it at `https://<your-domain>/app-ads.txt` (the root of the developer domain).
4. Wait for AdMob to verify it. This can take days.

---

## Store declarations

**Google Play.** Play Console, App content:
- Ads: answer "Yes, my app contains ads".
- Data safety: declare the data the ads SDK collects (device or other IDs, app interactions, diagnostics). Follow Google's [data disclosure guide](https://support.google.com/admob/answer/10243672).
- Advertising ID: declare that the app uses it for advertising. The SDK merges the `AD_ID` permission itself.

**App Store.** App Store Connect, App Privacy:
- Declare the data used for third-party advertising (identifiers, usage data) as collected and, if you use IDFA, as tracking.
- The SDK ships its own `PrivacyInfo.xcprivacy`, so the app's privacy manifest is unchanged.

These answers are your responsibility and depend on how you configure AdMob.

---

## Turning ads off

**At scaffold time.** `dart run tool/init.dart --no-ads` removes the code, config, dependency and this guide.

**Per build.** Set `ADS_ENABLED=false` in the env file. The SDK is never initialized and the consent form never shows in that flavor. The build still ships the SDK, the merged `AD_ID` permission, `NSUserTrackingUsageDescription` and the SKAdNetwork entries. A store app that will never show ads should be scaffolded with `--no-ads` instead.

**Remotely.** With Remote Config, these keys switch ads without a release. All default to on:

| Key                                  | Effect                                                |
| ------------------------------------ | ----------------------------------------------------- |
| `ads_enabled`                        | Master switch for every format, read once per launch  |
| `ads_banner_enabled`                 | Banners                                               |
| `ads_interstitial_enabled`           | Interstitials                                         |
| `ads_rewarded_enabled`               | Rewarded ads                                          |
| `ads_app_open_enabled`               | App open ads                                          |
| `ads_full_screen_min_interval_seconds` | Minimum seconds between full-screen ads (default 90) |

`ads_enabled` is read once, the first time ads start in a launch, and kept for the whole session. A value published while the app is running takes effect on the next launch, so ads never switch on or off mid-session and the consent form and ATT prompt never appear mid-session. Remote Config fetches in the background, so a change can need one extra launch to arrive. The per-format keys and the interval apply as soon as a fetch activates.

The minimum interval applies to interstitial and app open ads. A rewarded ad ignores it, because the user asked for it, but its close starts the interval for the next interstitial or app open ad. An app open ad is also blocked for a 5 second quiet period after any full-screen ad closes, which matters when the interval is set below 5.

**Per user.** `adFreeProvider` (`lib/features/ads/application/ad_free_provider.dart`) is the hook for "remove ads" purchases. It defaults to false. Override it where you create the `ProviderScope`. Treat "still loading" as ad-free, or the consent form and ATT prompt can run before the purchase state is known:

```dart
ProviderScope(
  overrides: [
    adFreeProvider.overrideWith(
      (ref) => ref.watch(purchaseProvider).value?.isPremium ?? true,
    ),
  ],
  child: const App(),
)
```

When it is true, no ad shows and the consent form is skipped. With `?? true` above, ads start only once the purchase state has resolved to not premium. The default `?? false` would let consent and ATT run while it is still loading.

---

## Showing interstitial and rewarded ads

The blueprint places a banner on Home and registers app open ads in `MainScaffold`. It does not place interstitials or rewarded ads. Call them where your app needs them. Both go through `AdsController` and never throw. Interstitials respect the frequency cap; rewarded ads do not, since the user asked for them.

Interstitial, at a natural break such as finishing a task:

```dart
final shown = await ref.read(adsControllerProvider).maybeShowInterstitial();
// shown is false when no ad was shown (off, capped, not loaded). Carry on either way.
```

Rewarded, when the user opts in for a reward:

```dart
final outcome = await ref.read(adsControllerProvider).showRewarded();
switch (outcome) {
  case RewardEarned(:final amount, :final type):
    // Grant the reward.
  case RewardDismissed():
    // The user closed the ad early. No reward.
  case RewardUnavailable():
    // No ad could be shown. Tell the user to try later.
}
```

App open ads: `AppOpenAdObserver` calls `maybeShowAppOpen()` only on a real return from the background (a `hidden` or `paused` state followed by `resumed`). System dialogs, permission prompts and Control Center do not count. They never show on cold start.

---

## Testing the EEA flow

1. Run a staging build, or a non-release production build.
2. Pass `ADS_DEBUG_GEOGRAPHY=eea` in the env file. The consent form behaves as in the EEA. This works on emulators and simulators only. On a physical device, also register it as a UMP test device with the hashed device ID printed in the log.
3. Reset consent between runs: uninstall and reinstall the app.
4. `ADS_DEBUG_GEOGRAPHY` has no effect on production release builds.

---

## Manual test checklist

```
[ ] Staging build shows Google test banner on Home
[ ] First launch shows the consent form (with ADS_DEBUG_GEOGRAPHY=eea)
[ ] Settings shows "Privacy options" after consent; tapping it reopens the form
[ ] iOS: the IDFA explainer, then Apple's tracking prompt, appear in order
[ ] Interstitial: shown once, not again inside the minimum interval
[ ] Rewarded: RewardEarned on completion, RewardDismissed on early close
[ ] App open: shows on return from background, not on cold start, not within 5 s of another full-screen ad
[ ] ADS_ENABLED=false: no ads, no consent form
[ ] adFreeProvider true: no ads, no consent form
[ ] Remote Config ads_enabled=false hides every format after a relaunch, not mid-session
[ ] Production release build: real ads load (use your own device as a test device)
[ ] No ad covers navigation or content
```

---

## Release guard

`make check-ads-config` runs automatically before `release-preflight`, `build-prod-ipa` and `build-prod-aab`. It reads the App IDs and ad unit IDs from the first existing of `.env.production`, `.env`. It only reads env files, never your shell environment. With neither `.env.production` nor `.env` present it prints a skip message and exits 0. It also exits 0 at once when `ADS_ENABLED` is not `true`. Otherwise:

| Case                                          | Result                                       |
| --------------------------------------------- | -------------------------------------------- |
| A production App ID is Google's sample ID     | fail                                         |
| A production ad unit ID is a Google test ID   | fail                                         |
| A production App ID is blank                  | fail                                         |
| An ad unit ID is blank                        | warning, that format is off on that platform |
| All four IDs of one platform are blank        | warning, consider `ADS_ENABLED=false` for this build |
