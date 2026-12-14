import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blueprint_app/core/utils/app_logger.dart';

void main() {
  late DebugPrintCallback originalDebugPrint;

  setUp(() {
    originalDebugPrint = debugPrint;
    debugPrint = (_, {wrapWidth}) {};
  });

  tearDown(() => debugPrint = originalDebugPrint);

  group('AppLogger.error', () {
    test(
      'Given Firebase is not initialized, When AppLogger.error is called with '
      'an error, Then it does not throw',
      () async {
        // Guards against throwing only, not against forwarding.
        initLogging();

        expect(
          () => const AppLogger('t').error('x', error: Exception('e')),
          returnsNormally,
        );
      },
    );
  });
}
