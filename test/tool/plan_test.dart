import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/app_id.dart';
import '../../tool/src/plan.dart';

void main() {
  group('dropAdmobPhase', () {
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
        dropAdmobPhase(input),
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

      final dropped = dropAdmobPhase(lines.join('\n'));

      expect(dropped, kept.join('\n'));
      expect(dropped, isNot(contains('A0D31F0E2F5C4B7A00ADB0B1')));
    });

    test('Given no AdMob phase, When dropped, Then text is unchanged', () {
      expect(dropAdmobPhase('a = b;\n'), 'a = b;\n');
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
