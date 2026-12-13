import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:blueprint_app/core/data/posthog_analytics_repository.dart';

class MockPosthog extends Mock implements Posthog {}

void main() {
  late MockPosthog posthog;
  late PostHogAnalyticsRepository repository;

  setUp(() {
    posthog = MockPosthog();
    when(
      () => posthog.capture(
        eventName: any(named: 'eventName'),
        properties: any(named: 'properties'),
      ),
    ).thenAnswer((_) async {});
    when(() => posthog.screen(screenName: any(named: 'screenName')))
        .thenAnswer((_) async {});
    when(() => posthog.reset()).thenAnswer((_) async {});
    repository = PostHogAnalyticsRepository(posthog);
  });

  group('captureEvent', () {
    test(
      'Given properties, When called, Then Posthog.capture is used',
      () async {
        await repository.captureEvent('e', properties: {'k': 'v'});

        verify(() => posthog.capture(eventName: 'e', properties: {'k': 'v'}))
            .called(1);
      },
    );

    test('Given the SDK throws, When called, Then it is swallowed', () async {
      when(
        () => posthog.capture(
          eventName: any(named: 'eventName'),
          properties: any(named: 'properties'),
        ),
      ).thenThrow(Exception('boom'));

      await expectLater(repository.captureEvent('e'), completes);
    });
  });

  group('captureScreen', () {
    test('Given a name, When called, Then Posthog.screen is used', () async {
      await expectLater(repository.captureScreen('Home'), completes);

      verify(() => posthog.screen(screenName: 'Home')).called(1);
    });

    test('Given the SDK throws, When called, Then it is swallowed', () async {
      when(() => posthog.screen(screenName: any(named: 'screenName')))
          .thenThrow(Exception('boom'));

      await expectLater(repository.captureScreen('Home'), completes);
    });
  });

  group('reset', () {
    test(
      'Given the repository, When called, Then Posthog.reset is used',
      () async {
        await expectLater(repository.reset(), completes);

        verify(() => posthog.reset()).called(1);
      },
    );

    test('Given the SDK throws, When called, Then it is swallowed', () async {
      when(() => posthog.reset()).thenThrow(Exception('boom'));

      await expectLater(repository.reset(), completes);
    });
  });
}
