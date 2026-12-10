import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:workmanager/workmanager.dart';
import 'package:blueprint_app/core/services/timezone_sync_service.dart';

class MockWorkmanager extends Mock implements Workmanager {}

void main() {
  test(
    'Given the app starts, When the periodic task is registered, Then it runs every 12 hours and keeps an existing schedule',
    () async {
      final workmanager = MockWorkmanager();
      when(
        () => workmanager.registerPeriodicTask(
          any(),
          any(),
          frequency: any(named: 'frequency'),
          initialDelay: any(named: 'initialDelay'),
          existingWorkPolicy: any(named: 'existingWorkPolicy'),
        ),
      ).thenAnswer((_) async {});

      await TimezoneSyncService.registerPeriodicTask(workmanager: workmanager);

      verify(
        () => workmanager.registerPeriodicTask(
          'blueprint_app.timezone.sync',
          'blueprint_app.timezone.sync',
          frequency: const Duration(hours: 12),
          initialDelay: const Duration(minutes: 15),
          existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        ),
      ).called(1);
    },
  );
}
