import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blueprint_app/core/domain/analytics_repository.dart';
import 'package:blueprint_app/core/router/analytics_route_observer.dart';

class _MockAnalytics extends Mock implements AnalyticsRepository {}

void main() {
  late _MockAnalytics analytics;
  late AnalyticsRouteObserver observer;

  PageRoute<void> page(String? name) => PageRouteBuilder<void>(
    settings: RouteSettings(name: name),
    pageBuilder: (_, _, _) => const SizedBox(),
  );

  setUp(() {
    analytics = _MockAnalytics();
    when(() => analytics.captureScreen(any())).thenAnswer((_) async {});
    observer = AnalyticsRouteObserver(analytics);
  });

  group('didPush', () {
    test(
      'Given a named PageRoute, When pushed, Then captureScreen gets its name',
      () {
        observer.didPush(page('/explore'), null);

        verify(() => analytics.captureScreen('/explore')).called(1);
      },
    );

    test(
      "Given the route named /, When pushed, Then the screen is root ('/')",
      () {
        observer.didPush(page('/'), null);

        verify(() => analytics.captureScreen("root ('/')")).called(1);
      },
    );

    for (final name in <String?>[null, '', '   ']) {
      test('Given the name "$name", When pushed, Then nothing is captured', () {
        observer.didPush(page(name), null);

        verifyNever(() => analytics.captureScreen(any()));
      });
    }

    test('Given a DialogRoute, When pushed, Then nothing is captured', () {
      final route = RawDialogRoute<void>(
        settings: const RouteSettings(name: '/dialog'),
        pageBuilder: (_, _, _) => const SizedBox(),
      );

      observer.didPush(route, null);

      verifyNever(() => analytics.captureScreen(any()));
    });
  });

  group('captureScreen failures', () {
    test(
      'Given captureScreen throws, When pushed, Then navigation is unaffected',
      () async {
        when(() => analytics.captureScreen(any())).thenThrow(Exception('x'));

        expect(() => observer.didPush(page('/a'), null), returnsNormally);
        await pumpEventQueue();
      },
    );

    test('Given captureScreen fails later, When pushed, Then the error is '
        'swallowed', () async {
      when(() => analytics.captureScreen(any()))
          .thenAnswer((_) => Future.error(Exception('x')));

      observer.didPush(page('/a'), null);
      await pumpEventQueue();

      verify(() => analytics.captureScreen('/a')).called(1);
    });
  });

  group('didReplace', () {
    test('When a route is replaced, Then the new route is captured', () {
      observer.didReplace(newRoute: page('/new'), oldRoute: page('/old'));

      verify(() => analytics.captureScreen('/new')).called(1);
      verifyNever(() => analytics.captureScreen('/old'));
    });

    test('Given no new route, When replaced, Then nothing is captured', () {
      observer.didReplace(oldRoute: page('/old'));

      verifyNever(() => analytics.captureScreen(any()));
    });
  });

  group('didPop', () {
    test('When a route is popped, Then the previous route is captured', () {
      observer.didPop(page('/top'), page('/previous'));

      verify(() => analytics.captureScreen('/previous')).called(1);
      verifyNever(() => analytics.captureScreen('/top'));
    });

    test('Given no previous route, When popped, Then nothing is captured', () {
      observer.didPop(page('/top'), null);

      verifyNever(() => analytics.captureScreen(any()));
    });
  });
}
