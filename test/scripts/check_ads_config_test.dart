import 'package:flutter_test/flutter_test.dart';

import '../../scripts/check_ads_config.dart';

const _sampleAndroid = 'ca-app-pub-3940256099942544~3347511713';
const _sampleIos = 'ca-app-pub-3940256099942544~1458002511';
const _liveAndroid = 'ca-app-pub-1111111111111111~2222222222';
const _liveIos = 'ca-app-pub-1111111111111111~3333333333';

const _unitKeys = [
  'ADMOB_BANNER_ANDROID',
  'ADMOB_BANNER_IOS',
  'ADMOB_INTERSTITIAL_ANDROID',
  'ADMOB_INTERSTITIAL_IOS',
  'ADMOB_REWARDED_ANDROID',
  'ADMOB_REWARDED_IOS',
  'ADMOB_APP_OPEN_ANDROID',
  'ADMOB_APP_OPEN_IOS',
];

Map<String, String> _liveEnv([Map<String, String> overrides = const {}]) => {
  'ADS_ENABLED': 'true',
  'ADMOB_APP_ID_ANDROID': _liveAndroid,
  'ADMOB_APP_ID_IOS': _liveIos,
  for (final k in _unitKeys) k: 'ca-app-pub-1111111111111111/4444444444',
  ...overrides,
};

List<Finding> _check(Map<String, String> env) => checkAdsConfig(env: env);

Iterable<Finding> _errors(List<Finding> f) =>
    f.where((x) => x.severity == Severity.error);
Iterable<Finding> _warnings(List<Finding> f) =>
    f.where((x) => x.severity == Severity.warning);

void main() {
  group('checkAdsConfig', () {
    test('Given ADS_ENABLED missing, When checked, Then no findings', () {
      expect(
        _check({
          'ADMOB_APP_ID_ANDROID': _sampleAndroid,
          'ADMOB_APP_ID_IOS': _sampleIos,
        }),
        isEmpty,
      );
    });

    test('Given ADS_ENABLED=false and sample App IDs, When checked, Then no '
        'findings', () {
      expect(
        _check({
          'ADS_ENABLED': 'false',
          'ADMOB_APP_ID_ANDROID': _sampleAndroid,
          'ADMOB_APP_ID_IOS': _sampleIos,
        }),
        isEmpty,
      );
    });

    test('Given a sample Android App ID, When checked, Then an error naming '
        'ADMOB_APP_ID_ANDROID', () {
      final f = _errors(
        _check(_liveEnv({'ADMOB_APP_ID_ANDROID': _sampleAndroid})),
      ).toList();
      expect(f, hasLength(1));
      expect(f.single.message, contains('ADMOB_APP_ID_ANDROID'));
    });

    test('Given a sample iOS App ID, When checked, Then an error naming '
        'ADMOB_APP_ID_IOS', () {
      final f = _errors(_check(_liveEnv({'ADMOB_APP_ID_IOS': _sampleIos})))
          .toList();
      expect(f, hasLength(1));
      expect(f.single.message, contains('ADMOB_APP_ID_IOS'));
    });

    test('Given a blank Android App ID, When checked, Then an error naming '
        'ADMOB_APP_ID_ANDROID', () {
      final f = _errors(_check(_liveEnv({'ADMOB_APP_ID_ANDROID': ''})))
          .toList();
      expect(f, hasLength(1));
      expect(f.single.message, contains('ADMOB_APP_ID_ANDROID'));
    });

    test('Given no iOS App ID key, When checked, Then an error naming '
        'ADMOB_APP_ID_IOS', () {
      final f = _errors(_check(_liveEnv()..remove('ADMOB_APP_ID_IOS')))
          .toList();
      expect(f, hasLength(1));
      expect(f.single.message, contains('ADMOB_APP_ID_IOS'));
    });

    test('Given an ad unit ID pasted as the iOS App ID, When checked, Then '
        'an error naming ADMOB_APP_ID_IOS', () {
      final f = _errors(
        _check(
          _liveEnv({
            'ADMOB_APP_ID_IOS': 'ca-app-pub-1111111111111111/3333333333',
          }),
        ),
      ).toList();
      expect(f, hasLength(1));
      expect(f.single.message, contains('ADMOB_APP_ID_IOS'));
    });

    test('Given an Android App ID with an inline comment, When checked, Then '
        'an error naming ADMOB_APP_ID_ANDROID', () {
      final f = _errors(
        _check(_liveEnv({'ADMOB_APP_ID_ANDROID': '$_liveAndroid # prod'})),
      ).toList();
      expect(f, hasLength(1));
      expect(f.single.message, contains('ADMOB_APP_ID_ANDROID'));
    });

    test('Given a test interstitial unit ID, When checked, Then an error '
        'naming the variable', () {
      final f = _errors(
        _check(
          _liveEnv({
            'ADMOB_INTERSTITIAL_IOS': 'ca-app-pub-3940256099942544/4411468910',
          }),
        ),
      ).toList();
      expect(f, hasLength(1));
      expect(f.single.message, contains('ADMOB_INTERSTITIAL_IOS'));
    });

    test('Given a blank rewarded unit ID, When checked, Then a warning '
        'naming the variable and no error', () {
      final f = _check(_liveEnv({'ADMOB_REWARDED_ANDROID': ''}));
      expect(_errors(f), isEmpty);
      expect(_warnings(f), hasLength(1));
      expect(_warnings(f).single.message, contains('ADMOB_REWARDED_ANDROID'));
    });

    test('Given all four iOS unit IDs blank, When checked, Then one extra '
        'warning suggests ADS_ENABLED=false', () {
      final f = _check(
        _liveEnv({
          'ADMOB_BANNER_IOS': '',
          'ADMOB_INTERSTITIAL_IOS': '',
          'ADMOB_REWARDED_IOS': '',
          'ADMOB_APP_OPEN_IOS': '',
        }),
      );
      expect(_errors(f), isEmpty);
      expect(_warnings(f), hasLength(5));
      expect(
        _warnings(f).where((w) => w.message.contains('ADS_ENABLED=false')),
        hasLength(1),
      );
    });

    test('Given only ADS_ENABLED=true, When checked, Then 2 errors and '
        '10 warnings', () {
      final f = _check({'ADS_ENABLED': 'true'});
      expect(_errors(f), hasLength(2));
      expect(_warnings(f), hasLength(10));
    });

    test('Given live IDs everywhere, When checked, Then no findings', () {
      expect(_check(_liveEnv()), isEmpty);
    });
  });

  group('parseEnv', () {
    test('Given comments, blanks and an empty value, When parsed, Then only '
        'real keys remain and empty stays empty', () {
      final env = parseEnv('# c\n\nA=1\nB=\n  # indented\nC=x=y\r\n');
      expect(env, {'A': '1', 'B': '', 'C': 'x=y'});
    });
  });

  group('pickEnvFile', () {
    test('Given both files, When picked, Then .env.production wins', () {
      expect(pickEnvFile((_) => true), '.env.production');
    });

    test('Given only .env, When picked, Then .env', () {
      expect(pickEnvFile((p) => p == '.env'), '.env');
    });

    test('Given neither, When picked, Then null', () {
      expect(pickEnvFile((_) => false), isNull);
    });
  });
}
