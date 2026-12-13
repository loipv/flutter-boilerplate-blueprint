import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:blueprint_app/core/domain/analytics_repository.dart';
import 'package:blueprint_app/core/utils/app_logger.dart';

/// PostHog-backed implementation of [AnalyticsRepository].
///
/// This is the ONLY file in the codebase that imports `posthog_flutter`.
/// Confined to `core/data/` per the SDK confinement rule.
class PostHogAnalyticsRepository implements AnalyticsRepository {
  PostHogAnalyticsRepository([Posthog? posthog])
    : _posthog = posthog ?? Posthog();

  final Posthog _posthog;
  static const _log = AppLogger('PostHogAnalyticsRepository');

  @override
  Future<void> captureEvent(
    String eventName, {
    Map<String, Object>? properties,
  }) async {
    try {
      await _posthog.capture(eventName: eventName, properties: properties);
    } catch (e, st) {
      // Swallow: analytics must never crash the app.
      _log.error('captureEvent failed', error: e, stackTrace: st);
    }
  }

  @override
  Future<void> captureScreen(String screenName) async {
    try {
      await _posthog.screen(screenName: screenName);
    } catch (e, st) {
      _log.error('captureScreen failed', error: e, stackTrace: st);
    }
  }

  @override
  Future<void> reset() async {
    try {
      await _posthog.reset();
    } catch (e, st) {
      _log.error('reset failed', error: e, stackTrace: st);
    }
  }
}
