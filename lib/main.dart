// BEGIN_CRASHLYTICS
import 'dart:async';

// END_CRASHLYTICS
import 'package:firebase_app_check/firebase_app_check.dart';
// BEGIN_FIREBASE_ANALYTICS
import 'package:firebase_analytics/firebase_analytics.dart';
// END_FIREBASE_ANALYTICS
// BEGIN_CRASHLYTICS
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
// END_CRASHLYTICS
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
// BEGIN_REMOTE_CONFIG
import 'package:firebase_remote_config/firebase_remote_config.dart';
// END_REMOTE_CONFIG
// BEGIN_GOOGLE
import 'package:google_sign_in/google_sign_in.dart';
// END_GOOGLE
// BEGIN_POSTHOG
import 'package:posthog_flutter/posthog_flutter.dart';
// END_POSTHOG
// BEGIN_SENTRY
import 'package:sentry_flutter/sentry_flutter.dart';
// END_SENTRY
import 'package:blueprint_app/app.dart';
import 'package:blueprint_app/core/config/app_env.dart';
// BEGIN_NOTIFICATIONS
import 'package:blueprint_app/core/services/timezone_sync_service.dart';
import 'package:workmanager/workmanager.dart';
// END_NOTIFICATIONS
// BEGIN_REMOTE_CONFIG
import 'package:blueprint_app/core/data/firebase_remote_config_repository.dart';
// END_REMOTE_CONFIG
import 'package:blueprint_app/core/utils/app_logger.dart';
// BEGIN_ADS
import 'package:blueprint_app/features/ads/application/ads_settings.dart';
import 'package:blueprint_app/features/ads/domain/ad_unit_ids.dart';
// END_ADS

// TODO: Generate one file per Firebase project with:
//   flutterfire configure --project=<staging-project-id> --out=lib/firebase_options_staging.dart
//   flutterfire configure --project=<production-project-id> --out=lib/firebase_options_production.dart
import 'package:blueprint_app/firebase_options_production.dart'
    as production_firebase;
import 'package:blueprint_app/firebase_options_staging.dart'
    as staging_firebase;

// Keys injected via --dart-define at build time from .env.<flavor>.
// Use `make run-staging` / `make run-prod`. If these are empty at runtime,
// run `fvm flutter clean` first.
// BEGIN_POSTHOG
const _postHogKey = String.fromEnvironment('POSTHOG_API_KEY');
const _postHogHost = String.fromEnvironment('POSTHOG_HOST');
// END_POSTHOG
// BEGIN_SENTRY
const _sentryDsn = String.fromEnvironment('SENTRY_DSN');
// END_SENTRY
// BEGIN_REMOTE_CONFIG
const _remoteConfigEnv = String.fromEnvironment('REMOTE_CONFIG_ENV');
// END_REMOTE_CONFIG
// BEGIN_ADS
const _adsEnabled = bool.fromEnvironment('ADS_ENABLED');
const _adsDebugGeography = String.fromEnvironment('ADS_DEBUG_GEOGRAPHY');
// END_ADS
const _firebaseAuthDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The flavor picks the environment, so bundle id and config cannot diverge.
  final env = AppEnv.fromFlavor(appFlavor);
  // Debug-build diagnostics (SDK logs, PostHog opt-out, Firebase Analytics
  // collection off) for this environment. Unused only when PostHog, Sentry and
  // Firebase Analytics are all removed.
  // ignore: unused_local_variable
  final verboseSdks = kDebugMode && env.verboseSdksInDebug;
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // BEGIN_POSTHOG
  assert(
    _postHogKey.isNotEmpty,
    'POSTHOG_API_KEY missing: run fvm flutter clean then make run-staging '
    'or make run-prod',
  );

  // 1. PostHog: fully anonymous, no person profiles
  final postHogConfig = PostHogConfig(_postHogKey)
    ..debug = verboseSdks
    ..optOut =
        verboseSdks // silence events in staging debug/simulator runs
    ..captureApplicationLifecycleEvents = true
    ..personProfiles = PostHogPersonProfiles.never;
  if (_postHogHost.isNotEmpty) {
    postHogConfig.host = _postHogHost;
  }
  await Posthog().setup(postHogConfig);
  await Posthog().register('environment', env.name);
  // END_POSTHOG

  // 2. Logging (must be before Firebase/Sentry init)
  initLogging();

  // 3. Firebase
  final firebaseOptions = switch (env) {
    AppEnv.staging => staging_firebase.DefaultFirebaseOptions.currentPlatform,
    AppEnv.production =>
      production_firebase.DefaultFirebaseOptions.currentPlatform,
  };
  env.ensureFirebaseConfigured(firebaseOptions.projectId);
  await Firebase.initializeApp(
    options: _firebaseAuthDomain.isEmpty
        ? firebaseOptions
        : FirebaseOptions(
            apiKey: firebaseOptions.apiKey,
            appId: firebaseOptions.appId,
            messagingSenderId: firebaseOptions.messagingSenderId,
            projectId: firebaseOptions.projectId,
            authDomain: _firebaseAuthDomain,
            storageBucket: firebaseOptions.storageBucket,
            databaseURL: firebaseOptions.databaseURL,
            measurementId: firebaseOptions.measurementId,
            trackingId: firebaseOptions.trackingId,
            deepLinkURLScheme: firebaseOptions.deepLinkURLScheme,
            androidClientId: firebaseOptions.androidClientId,
            iosClientId: firebaseOptions.iosClientId,
            iosBundleId: firebaseOptions.iosBundleId,
            appGroupId: firebaseOptions.appGroupId,
          ),
  );
  // BEGIN_CRASHLYTICS
  // A failed platform call must not stop the app from starting.
  try {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      !kDebugMode,
    );
  } catch (e, st) {
    const AppLogger('main').warning(
      'Crashlytics collection setting failed',
      error: e,
      stackTrace: st,
    );
  }
  // Set before SentryFlutter.init: Sentry chains the handlers it finds.
  // A failed report is swallowed: its rejected future would otherwise reach
  // PlatformDispatcher.onError again and loop.
  FlutterError.onError = (details) => unawaited(
    FirebaseCrashlytics.instance
        .recordFlutterFatalError(details)
        .catchError((Object _) {}),
  );
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(
      FirebaseCrashlytics.instance
          .recordError(error, stack, fatal: true)
          .catchError((Object _) {}),
    );
    return true;
  };
  // END_CRASHLYTICS
  // BEGIN_FIREBASE_ANALYTICS
  try {
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(
      !verboseSdks,
    );
  } catch (e, st) {
    const AppLogger(
      'main',
    ).warning('Analytics collection setting failed', error: e, stackTrace: st);
  }
  // END_FIREBASE_ANALYTICS

  // BEGIN_GOOGLE
  const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  await GoogleSignIn.instance.initialize(
    serverClientId: googleServerClientId.isNotEmpty
        ? googleServerClientId
        : null,
  );
  // END_GOOGLE

  // App Check: debug providers outside production release builds.
  // Staging always uses them, so never submit a staging build to the stores.
  const appCheckTokenIos = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN_IOS');
  const appCheckTokenAndroid = String.fromEnvironment(
    'APP_CHECK_DEBUG_TOKEN_ANDROID',
  );
  final useDebugAppCheck = env.alwaysUseDebugAppCheck || !kReleaseMode;
  await FirebaseAppCheck.instance.activate(
    providerAndroid: useDebugAppCheck
        ? AndroidDebugProvider(
            debugToken: appCheckTokenAndroid.isNotEmpty
                ? appCheckTokenAndroid
                : null,
          )
        : const AndroidPlayIntegrityProvider(),
    providerApple: useDebugAppCheck
        ? AppleDebugProvider(
            debugToken: appCheckTokenIos.isNotEmpty ? appCheckTokenIos : null,
          )
        : const AppleDeviceCheckProvider(),
  );
  // Pre-warm token so the first Firestore request is not denied
  try {
    await FirebaseAppCheck.instance.getToken(true);
  } catch (_) {}

  // BEGIN_REMOTE_CONFIG
  // Failures in initialize() are logged locally only: Sentry starts later.
  final remoteConfig = FirebaseRemoteConfigRepository(
    FirebaseRemoteConfig.instance,
  );
  await remoteConfig.initialize(
    environment: _remoteConfigEnv.isNotEmpty ? _remoteConfigEnv : env.name,
    minimumFetchInterval: env.remoteConfigMinFetchInterval,
  );
  // END_REMOTE_CONFIG

  // BEGIN_NOTIFICATIONS
  await Workmanager().initialize(timezoneSyncCallbackDispatcher);
  await TimezoneSyncService.registerPeriodicTask();
  // END_NOTIFICATIONS

  final overrides = <Override>[
    // BEGIN_REMOTE_CONFIG
    remoteConfigRepositoryProvider.overrideWithValue(remoteConfig),
    // END_REMOTE_CONFIG
    // BEGIN_ADS
    adsSettingsProvider.overrideWithValue(
      AdsSettings(
        enabled: _adsEnabled,
        useLiveIds: env == AppEnv.production && kReleaseMode,
        platform: defaultTargetPlatform == TargetPlatform.iOS
            ? AdPlatform.ios
            : AdPlatform.android,
        requestEeaDebugGeography: _adsDebugGeography == 'eea',
        unitIds: AdUnitIds.fromEnvironment,
      ),
    ),
    // END_ADS
  ];

  void startApp() =>
      runApp(ProviderScope(overrides: overrides, child: const App()));

  // BEGIN_SENTRY
  // 4. Sentry wraps runApp; captures Flutter framework errors automatically
  if (_sentryDsn.isNotEmpty) {
    await SentryFlutter.init((options) {
      options.dsn = _sentryDsn;
      options.environment = env.name;
      options.tracesSampleRate = env.sentryTracesSampleRate;
      options.sendDefaultPii = false;
      options.debug = verboseSdks;
      // BEGIN_CRASHLYTICS
      // Crashlytics owns native crashes when both are kept.
      options.enableNativeCrashHandling = false;
      // END_CRASHLYTICS
    }, appRunner: startApp);
    return;
  }
  // END_SENTRY
  startApp();
}
