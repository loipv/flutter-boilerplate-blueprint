import 'dart:developer' as developer;

// BEGIN_CRASHLYTICS
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
// END_CRASHLYTICS
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
// BEGIN_SENTRY
import 'package:sentry_flutter/sentry_flutter.dart';

// END_SENTRY

/// Initialise the root logging listener. Call once in `main()` before
/// any crash reporter is started.
///
/// - DEBUG: console output + DevTools
/// - RELEASE: console silenced
///
/// In both modes SEVERE (AppLogger.error) records with an error are forwarded
/// to whatever crash reporters the app includes, each in its own block in the
/// listener below.
void initLogging() {
  Logger.root.level = kReleaseMode ? Level.SEVERE : Level.ALL;

  Logger.root.onRecord.listen((record) {
    if (!kReleaseMode) {
      debugPrint(
        '[${record.level.name}] ${record.loggerName}: ${record.message}',
      );
      developer.log(
        record.message,
        name: record.loggerName,
        level: record.level.value,
        error: record.error,
        stackTrace: record.stackTrace,
      );
    }

    // BEGIN_SENTRY
    // Forward SEVERE (AppLogger.error) to Sentry in all modes.
    if (record.level >= Level.SEVERE && record.error != null) {
      Sentry.captureException(
        record.error,
        stackTrace: record.stackTrace,
        withScope: (scope) async {
          await scope.setTag('logger', record.loggerName);
          scope.setContexts('log', {'message': record.message});
        },
      );
    }
    // END_SENTRY

    // BEGIN_CRASHLYTICS
    // Forward SEVERE as a non-fatal. Runs before Firebase.initializeApp too,
    // so skip until it is ready. A failure is swallowed: logging from inside
    // this listener would re-enter the stream (Bad state) and loop at SEVERE.
    // The record was already printed above, so Crashlytics does not print it.
    if (record.level >= Level.SEVERE && record.error != null) {
      try {
        if (Firebase.apps.isNotEmpty) {
          unawaited(
            FirebaseCrashlytics.instance
                .recordError(
                  record.error,
                  record.stackTrace,
                  reason: '${record.loggerName}: ${record.message}',
                  printDetails: false,
                )
                .catchError((Object _) {}),
          );
        }
      } catch (_) {}
    }
    // END_CRASHLYTICS
  });
}

/// Lightweight structured logger backed by `package:logging`.
///
/// Usage:
/// ```dart
/// static const _log = AppLogger('MyRepository');
/// _log.info('Fetched 10 items');
/// _log.warning('Cache miss');
/// _log.error('Firestore timeout', error: e, stackTrace: st);
/// ```
class AppLogger {
  const AppLogger(this.name);
  final String name;

  Logger get _logger => Logger(name);

  void info(String message) => _logger.info(message);

  void warning(String message, {Object? error, StackTrace? stackTrace}) =>
      _logger.warning(message, error, stackTrace);

  /// Logs at SEVERE level. With an [error], forwarded in all modes to
  /// whatever crash reporters the app includes.
  void error(String message, {Object? error, StackTrace? stackTrace}) =>
      _logger.severe(message, error, stackTrace);
}
