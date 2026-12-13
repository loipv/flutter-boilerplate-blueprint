import 'package:flutter/widgets.dart';
import 'package:blueprint_app/core/domain/analytics_repository.dart';

/// Reports screen views to [AnalyticsRepository], whatever vendors it fans
/// out to. Follows the rules of PostHog's `PosthogObserver`: only
/// [PageRoute]s count, the name comes from `settings.name`, blank names are
/// skipped and `/` is sent as `root ('/')`.
class AnalyticsRouteObserver extends NavigatorObserver {
  AnalyticsRouteObserver(this._analytics);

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
    _analytics.captureScreen(name == '/' ? "root ('/')" : name);
  }
}
