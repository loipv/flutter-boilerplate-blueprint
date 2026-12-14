import 'package:flutter_test/flutter_test.dart';

import '../../scripts/crashlytics_app_id.dart';

String _json(List<String> ids) =>
    '{"client":[${ids.map((id) => '{"client_info":{"mobilesdk_app_id":"$id"}}').join(',')}]}';

void main() {
  group('crashlyticsAppId', () {
    test('Given one client, When read, Then returns its mobilesdk_app_id', () {
      expect(
        crashlyticsAppId(_json(['1:123:android:abc'])),
        '1:123:android:abc',
      );
    });

    test('Given two clients, When read, Then FormatException lists both IDs and APP_ID=', () {
      expect(
        () => crashlyticsAppId(_json(['1:1:android:a', '1:2:android:b'])),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('1:1:android:a'),
              contains('1:2:android:b'),
              contains('APP_ID='),
            ),
          ),
        ),
      );
    });

    test('Given no client key, When read, Then throws FormatException', () {
      expect(() => crashlyticsAppId('{}'), throwsFormatException);
    });

    test(
      'Given an empty client list, When read, Then throws FormatException',
      () {
        expect(() => crashlyticsAppId('{"client":[]}'), throwsFormatException);
      },
    );

    test('Given invalid JSON, When read, Then throws FormatException', () {
      expect(() => crashlyticsAppId('not json'), throwsFormatException);
    });
  });
}
