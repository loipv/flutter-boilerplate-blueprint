import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:blueprint_app/core/domain/analytics_repository.dart';
import 'package:blueprint_app/core/utils/app_logger.dart';
// BEGIN_POSTHOG
import 'package:blueprint_app/core/data/posthog_analytics_repository.dart';
// END_POSTHOG
// BEGIN_FIREBASE_ANALYTICS
import 'package:blueprint_app/core/data/firebase_analytics_repository.dart';
// END_FIREBASE_ANALYTICS

part 'app_analytics_repository.g.dart';

/// Fans every analytics call out to each kept vendor, concurrently.
///
/// One vendor failing or stalling never stops the others, and a failure never
/// reaches the caller.
/// This file imports no vendor SDK; each vendor lives in its own file.
class AppAnalyticsRepository implements AnalyticsRepository {
  AppAnalyticsRepository(this.vendors);

  static const _log = AppLogger('AppAnalyticsRepository');

  @visibleForTesting
  final List<AnalyticsRepository> vendors;

  @override
  Future<void> captureEvent(
    String eventName, {
    Map<String, Object>? properties,
  }) => _forEach(
    'captureEvent',
    (vendor) => vendor.captureEvent(eventName, properties: properties),
  );

  @override
  Future<void> captureScreen(String screenName) =>
      _forEach('captureScreen', (vendor) => vendor.captureScreen(screenName));

  @override
  Future<void> reset() => _forEach('reset', (vendor) => vendor.reset());

  Future<void> _forEach(
    String method,
    Future<void> Function(AnalyticsRepository vendor) call,
  ) async {
    await Future.wait(
      vendors.map((vendor) async {
        try {
          await call(vendor);
        } catch (e, st) {
          _log.error(
            '$method failed in ${vendor.runtimeType}',
            error: e,
            stackTrace: st,
          );
        }
      }),
    );
  }
}

/// Exposes the fan-out repository so consumers never depend on a vendor.
@Riverpod(keepAlive: true)
AppAnalyticsRepository analyticsRepository(Ref ref) {
  return AppAnalyticsRepository([
    // BEGIN_POSTHOG
    PostHogAnalyticsRepository(),
    // END_POSTHOG
    // BEGIN_FIREBASE_ANALYTICS
    FirebaseAnalyticsRepository(),
    // END_FIREBASE_ANALYTICS
  ]);
}
