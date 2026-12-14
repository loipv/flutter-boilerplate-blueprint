import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/fs.dart';
import '../../tool/src/manifest.dart';
import '../../tool/src/markers.dart';
import '../../tool/src/options.dart';

void main() {
  test('Given every text file in the repo, When markers are scanned, '
      'Then each has a known name', () {
    final unknown = <String>[];
    for (final path in listFiles(skipDirs)) {
      if (!isTextFile(path)) continue;
      final String? text;
      try {
        text = readUtf8OrNull(path);
      } on FileSystemException {
        // Other tests in the same run may delete their scratch files (for
        // example under coverage/) between the walk and this read.
        continue;
      }
      if (text == null) continue;
      for (final m in markerNames(text)) {
        if (!knownMarkers.contains(m.name)) {
          unknown.add('$path:${m.line}: ${m.name}');
        }
      }
    }
    expect(unknown, isEmpty);
  });

  test('Given the feature rules, When knownMarkers is read, '
      'Then it holds every feature marker plus BLUEPRINT', () {
    expect(knownMarkers, containsAll(['BLUEPRINT', 'SENTRY', 'ANON']));
    for (final rule in featureRules.values) {
      expect(knownMarkers, containsAll(rule.markers));
    }
  });

  test('Given ads, When its rule is read, Then it strips ADS', () {
    expect(featureRules[Feature.ads]!.markers, contains('ADS'));
  });

  test('Given ads, When its rule is read, Then it removes lib/features/ads, '
      'the guard script and its test, and docs/ads_setup.md', () {
    expect(
      featureRules[Feature.ads]!.paths,
      containsAll([
        'lib/features/ads',
        'scripts/check_ads_config.dart',
        'test/scripts/check_ads_config_test.dart',
        'docs/ads_setup.md',
      ]),
    );
  });

  test('Given firebaseAnalytics, When its rule is read, Then it strips '
      'FIREBASE_ANALYTICS and removes its repository and test', () {
    final rule = featureRules[Feature.firebaseAnalytics]!;
    expect(rule.markers, ['FIREBASE_ANALYTICS']);
    expect(rule.paths, ['lib/core/data/firebase_analytics_repository.dart']);
    expect(
      testMirror(rule.paths.single),
      'test/core/data/firebase_analytics_repository_test.dart',
    );
  });

  test('Given posthog, When its rule is read, Then it also removes its '
      'repository and test', () {
    final rule = featureRules[Feature.posthog]!;
    expect(rule.markers, ['POSTHOG']);
    expect(rule.paths, ['lib/core/data/posthog_analytics_repository.dart']);
    expect(
      testMirror(rule.paths.single),
      'test/core/data/posthog_analytics_repository_test.dart',
    );
  });

  test('Given crashlytics, When its rule is read, Then it strips CRASHLYTICS '
      'and removes the app id script and its test', () {
    final rule = featureRules[Feature.crashlytics]!;
    expect(rule.markers, ['CRASHLYTICS']);
    expect(
      rule.paths,
      containsAll([
        'scripts/crashlytics_app_id.dart',
        'test/scripts/crashlytics_app_id_test.dart',
      ]),
    );
  });

  test('Given remoteConfig, When its rule is read, '
      'Then it strips REMOTE_CONFIG only', () {
    expect(featureRules[Feature.remoteConfig]!.markers, ['REMOTE_CONFIG']);
    expect(featureRules[Feature.remoteConfig]!.paths, isEmpty);
  });

  test('Given an .arb path, When isTextFile, Then true', () {
    expect(isTextFile('lib/l10n/app_en.arb'), isTrue);
  });

  test('Given featureRules, When read, Then ads has arbKeyPrefixes [ads] '
      'and posthog has none', () {
    expect(featureRules[Feature.ads]!.arbKeyPrefixes, ['ads']);
    expect(featureRules[Feature.posthog]!.arbKeyPrefixes, isEmpty);
  });
}
