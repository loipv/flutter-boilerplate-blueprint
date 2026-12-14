import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:blueprint_app/core/domain/analytics_repository.dart';
import 'package:blueprint_app/core/utils/app_logger.dart';

/// Reports screen views to [AnalyticsRepository], whatever vendors it fans
/// out to. Follows the rules of PostHog's `PosthogObserver`: only
/// [PageRoute]s count, the name comes from `settings.name`, blank names are
/// skipped and `/` is sent as `root ('/')`. A failed report is logged and
/// never reaches navigation.
class AnalyticsRouteObserver extends NavigatorObserver {
  AnalyticsRouteObserver(this._analytics);

  static const _log = AppLogger('AnalyticsRouteObserver');

  final AnalyticsRepository _analytics;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _capture(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _capture(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _capture(previousRoute);

  void _capture(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    final name = route.settings.name;
    if (name == null || name.trim().isEmpty) return;
    unawaited(_send(name == '/' ? "root ('/')" : name));
  }

  Future<void> _send(String screenName) async {
    try {
      await _analytics.captureScreen(screenName);
    } catch (e, st) {
      _log.error('captureScreen failed', error: e, stackTrace: st);
    }
  }
}
