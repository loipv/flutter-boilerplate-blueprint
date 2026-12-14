import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:blueprint_app/core/data/app_analytics_repository.dart';
import 'package:blueprint_app/core/domain/analytics_repository.dart';
// BEGIN_POSTHOG
import 'package:blueprint_app/core/data/posthog_analytics_repository.dart';

// END_POSTHOG
// BEGIN_FIREBASE_ANALYTICS
import 'package:blueprint_app/core/data/firebase_analytics_repository.dart';

// END_FIREBASE_ANALYTICS

class _MockVendor extends Mock implements AnalyticsRepository {}

void main() {
  late _MockVendor first;
  late _MockVendor second;
  late AppAnalyticsRepository repository;

  setUp(() {
    first = _MockVendor();
    second = _MockVendor();
    for (final vendor in [first, second]) {
      when(
        () => vendor.captureEvent(any(), properties: any(named: 'properties')),
      ).thenAnswer((_) async {});
      when(() => vendor.captureScreen(any())).thenAnswer((_) async {});
      when(vendor.reset).thenAnswer((_) async {});
    }
    repository = AppAnalyticsRepository([first, second]);
  });

  group('captureEvent', () {
    test('Given two vendors, When captureEvent, Then both receive the name and properties', () async {
      await repository.captureEvent('e', properties: {'k': 'v'});

      verify(() => first.captureEvent('e', properties: {'k': 'v'})).called(1);
      verify(() => second.captureEvent('e', properties: {'k': 'v'})).called(1);
    });

    test('Given the first vendor throws, When captureEvent, Then the second still receives it and the call completes', () async {
      when(
        () => first.captureEvent(any(), properties: any(named: 'properties')),
      ).thenThrow(Exception('x'));

      await expectLater(repository.captureEvent('e'), completes);

      verify(() => second.captureEvent('e')).called(1);
    });
  });

  test('Given the first vendor has not finished, When captureEvent, Then the '
      'second already received it', () async {
    final pending = Completer<void>();
    when(() => first.captureEvent(any(), properties: any(named: 'properties')))
        .thenAnswer((_) => pending.future);

    final call = repository.captureEvent('e');

    verify(() => second.captureEvent('e')).called(1);
    pending.complete();
    await expectLater(call, completes);
  });

  group('captureScreen', () {
    test(
      'Given two vendors, When captureScreen and reset, Then both receive them',
      () async {
        await repository.captureScreen('Home');
        await repository.reset();

        verify(() => first.captureScreen('Home')).called(1);
        verify(() => second.captureScreen('Home')).called(1);
        verify(() => first.reset()).called(1);
        verify(() => second.reset()).called(1);
      },
    );

    test('Given the first vendor throws, When captureScreen, Then the second still receives it and the call completes', () async {
      when(() => first.captureScreen(any())).thenThrow(Exception('x'));

      await expectLater(repository.captureScreen('Home'), completes);

      verify(() => second.captureScreen('Home')).called(1);
    });
  });

  group('reset', () {
    test('Given the first vendor throws, When reset, Then the second still receives it and the call completes', () async {
      when(() => first.reset()).thenThrow(Exception('x'));

      await expectLater(repository.reset(), completes);

      verify(() => second.reset()).called(1);
    });
  });

  test(
    'Given no vendors, When every method is called, Then each completes',
    () async {
      final empty = AppAnalyticsRepository(const []);

      await expectLater(empty.captureEvent('e'), completes);
      await expectLater(empty.captureScreen('Home'), completes);
      await expectLater(empty.reset(), completes);
    },
  );

  test('Given the provider, When read, Then it lists the kept vendors', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final vendors = container.read(analyticsRepositoryProvider).vendors;

    expect(vendors, [
      // BEGIN_POSTHOG
      isA<PostHogAnalyticsRepository>(),
      // END_POSTHOG
      // BEGIN_FIREBASE_ANALYTICS
      isA<FirebaseAnalyticsRepository>(),
      // END_FIREBASE_ANALYTICS
    ]);
  });
}
