import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/app_id.dart';
import '../../tool/src/options.dart';
import '../../tool/src/plan.dart';

void main() {
  const admobId = 'A0D31F0E2F5C4B7A00ADB0B1';
  const admobName = 'Set AdMob App ID';
  const crashId = 'C4A5B1E02F5C4B7A00C4A5B1';
  const crashName = 'Upload Crashlytics Symbols';

  group('dropBuildPhase', () {
    test('Given the AdMob phase and its buildPhases entry, When dropped, '
        'Then both go and the rest stays', () {
      const input =
          '\t\t\t\t025FBB752F4BF4CD00C4ECE1 /* Copy GoogleService-Info.plist */,\n'
          '\t\t\t\tA0D31F0E2F5C4B7A00ADB0B1 /* Set AdMob App ID */,\n'
          '\t\t\t\t9705A1C41CF9048500538489 /* Embed Frameworks */,\n'
          '\t\tA0D31F0E2F5C4B7A00ADB0B1 /* Set AdMob App ID */ = {\n'
          '\t\t\tisa = PBXShellScriptBuildPhase;\n'
          '\t\t\tshellScript = "x\\ny\\n";\n'
          '\t\t};\n'
          '\t\t3B06AD1E1E4923F5004D2608 /* Thin Binary */ = {\n';
      expect(
        dropBuildPhase(input, id: admobId, name: admobName),
        '\t\t\t\t025FBB752F4BF4CD00C4ECE1 /* Copy GoogleService-Info.plist */,\n'
        '\t\t\t\t9705A1C41CF9048500538489 /* Embed Frameworks */,\n'
        '\t\t3B06AD1E1E4923F5004D2608 /* Thin Binary */ = {\n',
      );
    });

    test('Given the committed pbxproj, When dropped, Then only the AdMob '
        'phase block and its buildPhases entry are removed', () {
      const phase = 'A0D31F0E2F5C4B7A00ADB0B1 /* Set AdMob App ID */';
      final lines = File(pbxprojPath).readAsLinesSync();
      final start = lines.indexOf('\t\t$phase = {');
      expect(start, isNot(-1));
      final end = lines.indexOf('\t\t};', start);
      final kept = [
        for (var i = 0; i < lines.length; i++)
          if ((i < start || i > end) && lines[i] != '\t\t\t\t$phase,') lines[i],
      ];
      expect(kept.length, lines.length - (end - start + 1) - 1);

      final dropped = dropBuildPhase(
        lines.join('\n'),
        id: admobId,
        name: admobName,
      );

      expect(dropped, kept.join('\n'));
      expect(dropped, isNot(contains('A0D31F0E2F5C4B7A00ADB0B1')));
    });

    test('Given no AdMob phase, When dropped, Then text is unchanged', () {
      expect(
        dropBuildPhase('a = b;\n', id: admobId, name: admobName),
        'a = b;\n',
      );
    });
  });

  group('dropBuildPhase (Crashlytics)', () {
    test('Given the committed pbxproj, When the Crashlytics phase is dropped, '
        'Then only its block and buildPhases entry are removed', () {
      const phase = '$crashId /* $crashName */';
      final lines = File(pbxprojPath).readAsLinesSync();
      final start = lines.indexOf('\t\t$phase = {');
      expect(start, isNot(-1));
      final end = lines.indexOf('\t\t};', start);
      final kept = [
        for (var i = 0; i < lines.length; i++)
          if ((i < start || i > end) && lines[i] != '\t\t\t\t$phase,') lines[i],
      ];
      expect(kept.length, lines.length - (end - start + 1) - 1);

      final dropped = dropBuildPhase(
        lines.join('\n'),
        id: crashId,
        name: crashName,
      );

      expect(dropped, kept.join('\n'));
      expect(dropped, isNot(contains(crashId)));
      expect(dropped, contains(admobId));
    });

    test(
      'Given no Crashlytics phase, When dropped, Then text is unchanged',
      () {
        expect(
          dropBuildPhase('a = b;\n', id: crashId, name: crashName),
          'a = b;\n',
        );
      },
    );
  });

  group('removeAdIdPermission', () {
    const remove =
        '<uses-permission android:name="com.google.android.gms.permission.AD_ID" '
        'tools:node="remove"/>';

    test('Given a manifest without tools, When called twice, Then the '
        'namespace and the line appear once, first in the manifest', () {
      const input =
          '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
          '    <uses-permission android:name="x"/>\n'
          '</manifest>\n';

      final once = removeAdIdPermission(input);
      final twice = removeAdIdPermission(once);

      expect(twice, once);
      expect(
        once,
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
        'xmlns:tools="http://schemas.android.com/tools">\n'
        '    $remove\n'
        '    <uses-permission android:name="x"/>\n'
        '</manifest>\n',
      );
    });

    test('Given a manifest with the tools namespace, When called, Then it '
        'is not declared twice', () {
      const input =
          '<manifest xmlns:android="a" xmlns:tools="http://schemas.android.com/tools">\n'
          '</manifest>\n';

      final out = removeAdIdPermission(input);

      expect('xmlns:tools'.allMatches(out), hasLength(1));
      expect(out, contains(remove));
    });

    test('Given an AD_ID removal with other attribute order, When called, '
        'Then the manifest is unchanged', () {
      const input =
          '<manifest xmlns:android="a" xmlns:tools="t">\n'
          '    <uses-permission tools:node="remove" '
          'android:name="com.google.android.gms.permission.AD_ID" />\n'
          '</manifest>\n';

      expect(removeAdIdPermission(input), input);
    });

    test('Given CRLF line endings, When called, Then the added line uses '
        'CRLF', () {
      const input =
          '<manifest xmlns:android="a">\r\n'
          '  <application/>\r\n'
          '</manifest>\r\n';

      final out = removeAdIdPermission(input);

      expect(out, contains('>\r\n  $remove\r\n  <application/>'));
      expect(out.replaceAll('\r\n', ''), isNot(contains('\n')));
    });

    test(
      'Given a self-closing manifest, When called, Then it is unchanged',
      () {
        const input = '<manifest xmlns:android="a"/>\n';

        expect(removeAdIdPermission(input), input);
      },
    );
  });

  group('InitPlan.prepare AD_ID', () {
    const manifest = 'android/app/src/main/AndroidManifest.xml';

    test('Given ads disabled and Firebase Analytics kept, When planned, Then '
        'the manifest removes AD_ID', () {
      final plan = InitPlan.prepare(_options({Feature.ads}));

      expect(plan.writes[manifest], contains('tools:node="remove"'));
    });

    test('Given ads and Firebase Analytics disabled, When planned, Then the '
        'manifest has no AD_ID removal', () {
      final plan = InitPlan.prepare(
        _options({Feature.ads, Feature.firebaseAnalytics}),
      );

      expect(plan.writes[manifest], isNot(contains('AD_ID')));
    });
  });

  group('dropFunctions', () {
    test('Given functions and emulators.functions, '
        'When dropped, Then both are removed and other keys stay', () {
      const input = '''
{
  "firestore": {"rules": "firestore.rules"},
  "functions": [{"source": "functions"}],
  "emulators": {
    "auth": {"port": 9099},
    "functions": {"port": 5001},
    "ui": {"enabled": false},
    "singleProjectMode": true
  }
}
''';
      final json = jsonDecode(dropFunctions(input)) as Map<String, dynamic>;

      expect(json.containsKey('functions'), isFalse);
      expect(json['firestore'], {'rules': 'firestore.rules'});
      expect(json['emulators'], {
        'auth': {'port': 9099},
        'ui': {'enabled': false},
        'singleProjectMode': true,
      });
    });

    test(
      'Given no emulators key, When dropped, Then only functions is removed',
      () {
        const input =
            '{"storage": {"rules": "storage.rules"}, '
            '"functions": []}';
        final json = jsonDecode(dropFunctions(input)) as Map<String, dynamic>;

        expect(json, {
          'storage': {'rules': 'storage.rules'},
        });
      },
    );

    test(
      'Given a non-object emulators value, When dropped, Then it is left as is',
      () {
        const input = '{"emulators": [], "functions": []}';
        final json = jsonDecode(dropFunctions(input)) as Map<String, dynamic>;

        expect(json, {'emulators': <dynamic>[]});
      },
    );

    test('Given invalid JSON, When dropped, Then it throws InitFailure', () {
      expect(() => dropFunctions('{'), throwsA(isA<InitFailure>()));
    });

    test('Given a JSON array, When dropped, Then it throws InitFailure', () {
      expect(() => dropFunctions('[]'), throwsA(isA<InitFailure>()));
    });
  });

  group('dropArbKeys', () {
    test('Given adsPrivacyOptions and @adsPrivacyOptions, '
        'When dropped with [ads], Then both are gone and other keys remain '
        'in their original order', () {
      const input =
          '{"@@locale": "en", "appTitle": "A", "adsPrivacyOptions": "P", '
          '"@adsPrivacyOptions": {"description": "d"}, "zebra": "z"}';
      final json = jsonDecode(dropArbKeys(input, ['ads'])) as Map;

      expect(json.keys.toList(), ['@@locale', 'appTitle', 'zebra']);
    });

    test('Given a key address, When dropped with [ads], Then it is kept', () {
      final json = jsonDecode(
        dropArbKeys('{"address": "a", "ads": "x"}', ['ads']),
      ) as Map;

      expect(json.keys.toList(), ['address']);
    });

    test('Given non-ASCII values, When dropped, Then they are written '
        'unescaped with 2-space indentation and a trailing newline', () {
      final out = dropArbKeys('{"a": "Xin chào", "adsX": "y"}', ['ads']);

      expect(out, '{\n  "a": "Xin chào"\n}\n');
    });

    test(
      'Given invalid JSON, When dropped, Then the InitFailure names the file',
      () {
        expect(
          () => dropArbKeys('{', ['ads'], path: 'lib/l10n/app_vi.arb'),
          throwsA(
            isA<InitFailure>().having(
              (e) => e.message,
              'message',
              startsWith('lib/l10n/app_vi.arb: '),
            ),
          ),
        );
      },
    );

    test(
      'Given a JSON array, When dropped, Then the InitFailure names the file',
      () {
        expect(
          () => dropArbKeys('[]', ['ads'], path: 'lib/l10n/app_vi.arb'),
          throwsA(
            isA<InitFailure>().having(
              (e) => e.message,
              'message',
              'lib/l10n/app_vi.arb is not a JSON object; nothing was changed.',
            ),
          ),
        );
      },
    );
  });
}

InitOptions _options(Set<Feature> disabled) => InitOptions(
  name: 'blueprint_ci',
  org: 'com.example',
  title: 'Blueprint',
  description: 'd',
  disabled: disabled,
);
