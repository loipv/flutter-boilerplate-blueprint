import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:blueprint_app/core/domain/analytics_repository.dart';
import 'package:blueprint_app/core/utils/app_logger.dart';

/// Firebase Analytics implementation of [AnalyticsRepository].
///
/// Confined to `core/data/` per the SDK confinement rule. The SDK is resolved
/// lazily so constructing this never touches Firebase.
class FirebaseAnalyticsRepository implements AnalyticsRepository {
  FirebaseAnalyticsRepository([FirebaseAnalytics? analytics])
    : _analytics = analytics;

  static const _log = AppLogger('FirebaseAnalyticsRepository');
  static final _validName = RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,39}$');
  static const _reservedPrefixes = ['firebase_', 'google_', 'ga_'];
  static const _maxParameters = 25;
  static const _maxValueLength = 100;

  final FirebaseAnalytics? _analytics;

  @override
  Future<void> captureEvent(
    String eventName, {
    Map<String, Object>? properties,
  }) async {
    if (!_isValidName(eventName)) {
      _log.warning('Dropped event with invalid Firebase name: "$eventName"');
      return;
    }
    try {
      final sdk = _analytics ?? FirebaseAnalytics.instance;
      await sdk.logEvent(
        name: eventName,
        parameters: _toParameters(eventName, properties),
      );
    } catch (e, st) {
      _log.error('captureEvent failed', error: e, stackTrace: st);
    }
  }

  @override
  Future<void> captureScreen(String screenName) async {
    try {
      final sdk = _analytics ?? FirebaseAnalytics.instance;
      await sdk.logScreenView(screenName: screenName);
    } catch (e, st) {
      _log.error('captureScreen failed', error: e, stackTrace: st);
    }
  }

  @override
  Future<void> reset() async {
    try {
      final sdk = _analytics ?? FirebaseAnalytics.instance;
      await sdk.resetAnalyticsData();
    } catch (e, st) {
      _log.error('reset failed', error: e, stackTrace: st);
    }
  }

  /// Event and parameter names share Firebase's rules.
  static bool _isValidName(String name) =>
      _validName.hasMatch(name) && !_reservedPrefixes.any(name.startsWith);

  /// Keeps what Firebase would accept: valid names only, at most
  /// [_maxParameters] of them. Each drop is logged as a warning.
  static Map<String, Object>? _toParameters(
    String eventName,
    Map<String, Object>? properties,
  ) {
    if (properties == null) return null;
    final parameters = <String, Object>{};
    for (final MapEntry(:key, :value) in properties.entries) {
      if (!_isValidName(key)) {
        _log.warning(
          'Dropped parameter with invalid Firebase name "$key" '
          'from "$eventName"',
        );
      } else if (parameters.length == _maxParameters) {
        _log.warning(
          'Dropped parameter "$key" from "$eventName": Firebase keeps '
          '$_maxParameters per event',
        );
      } else {
        parameters[key] = _toParameter(value);
      }
    }
    return parameters;
  }

  /// Firebase accepts only [String] and [num]; everything else (a `bool`
  /// becomes 'true'/'false') is sent as its string form. Strings are cut to
  /// [_maxValueLength] characters, as Firebase would.
  static Object _toParameter(Object value) {
    if (value is num) return value;
    final text = value.toString();
    if (text.runes.length <= _maxValueLength) return text;
    return String.fromCharCodes(text.runes.take(_maxValueLength));
  }
}
