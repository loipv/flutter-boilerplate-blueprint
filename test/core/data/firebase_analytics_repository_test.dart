import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:blueprint_app/core/data/firebase_analytics_repository.dart';

class MockFirebaseAnalytics extends Mock implements FirebaseAnalytics {}

void main() {
  late MockFirebaseAnalytics analytics;
  late FirebaseAnalyticsRepository repository;

  setUp(() {
    analytics = MockFirebaseAnalytics();
    when(
      () => analytics.logEvent(
        name: any(named: 'name'),
        parameters: any(named: 'parameters'),
      ),
    ).thenAnswer((_) async {});
    when(() => analytics.logScreenView(screenName: any(named: 'screenName')))
        .thenAnswer((_) async {});
    when(analytics.resetAnalyticsData).thenAnswer((_) async {});
    repository = FirebaseAnalyticsRepository(analytics);
  });

  group('captureEvent', () {
    test('Given a valid name and mixed properties, When captureEvent, Then logEvent gets strings and numbers', () async {
      await repository.captureEvent(
        'e',
        properties: {
          's': 'a',
          'i': 1,
          'd': 1.5,
          'b': true,
          'l': [1, 2],
        },
      );

      verify(
        () => analytics.logEvent(
          name: 'e',
          parameters: {'s': 'a', 'i': 1, 'd': 1.5, 'b': 'true', 'l': '[1, 2]'},
        ),
      ).called(1);
    });

    test('Given no properties, When captureEvent, Then logEvent gets null parameters', () async {
      await repository.captureEvent('e');

      verify(() => analytics.logEvent(name: 'e', parameters: null)).called(1);
    });

    test(
      'Given a 40-char name, When captureEvent, Then logEvent is called',
      () async {
        final name = 'a' * 40;

        await repository.captureEvent(name);

        verify(() => analytics.logEvent(name: name)).called(1);
      },
    );

    test(
      'Given a parameter with an invalid name, When captureEvent, Then it is '
      'dropped and the rest are sent',
      () async {
        await repository.captureEvent(
          'e',
          properties: {'ok': 1, 'firebase_x': 2, '1bad': 3},
        );

        verify(() => analytics.logEvent(name: 'e', parameters: {'ok': 1}))
            .called(1);
      },
    );

    test('Given 26 parameters, When captureEvent, Then only the first 25 are '
        'sent', () async {
      final properties = {for (var i = 0; i < 26; i++) 'p$i': i};

      await repository.captureEvent('e', properties: properties);

      final sent =
          verify(
                () => analytics.logEvent(
                  name: 'e',
                  parameters: captureAny(named: 'parameters'),
                ),
              ).captured.single
              as Map<String, Object>;
      expect(sent.keys, [for (var i = 0; i < 25; i++) 'p$i']);
    });

    test('Given a 101-character value, When captureEvent, Then 100 characters '
        'are sent', () async {
      await repository.captureEvent('e', properties: {'k': 'a' * 101});

      verify(() => analytics.logEvent(name: 'e', parameters: {'k': 'a' * 100}))
          .called(1);
    });

    for (final name in [
      '',
      'a' * 41,
      '1abc',
      '_abc',
      'has-dash',
      'has space',
      'firebase_x',
      'google_x',
      'ga_x',
    ]) {
      test(
        'Given an invalid name "$name", When captureEvent, Then logEvent is never called',
        () async {
          await repository.captureEvent(name);

          verifyNever(
            () => analytics.logEvent(
              name: any(named: 'name'),
              parameters: any(named: 'parameters'),
            ),
          );
        },
      );
    }

    test(
      'Given logEvent throws, When captureEvent, Then it completes',
      () async {
        when(
          () => analytics.logEvent(
            name: any(named: 'name'),
            parameters: any(named: 'parameters'),
          ),
        ).thenThrow(Exception('x'));

        await expectLater(repository.captureEvent('e'), completes);
      },
    );

    test('Given no SDK passed and Firebase not initialized, When captureEvent, Then it completes', () async {
      await expectLater(
        FirebaseAnalyticsRepository().captureEvent('e'),
        completes,
      );
    });
  });

  group('captureScreen', () {
    test(
      'Given a screen name, When captureScreen, Then logScreenView gets it',
      () async {
        await repository.captureScreen('Home');

        verify(() => analytics.logScreenView(screenName: 'Home')).called(1);
      },
    );

    test(
      'Given logScreenView throws, When captureScreen, Then it completes',
      () async {
        when(
          () => analytics.logScreenView(screenName: any(named: 'screenName')),
        ).thenThrow(Exception('x'));

        await expectLater(repository.captureScreen('Home'), completes);
      },
    );
  });

  group('reset', () {
    test('When reset, Then resetAnalyticsData is called', () async {
      await repository.reset();

      verify(() => analytics.resetAnalyticsData()).called(1);
    });

    test(
      'Given resetAnalyticsData throws, When reset, Then it completes',
      () async {
        when(analytics.resetAnalyticsData).thenThrow(Exception('x'));

        await expectLater(repository.reset(), completes);
      },
    );
  });
}
