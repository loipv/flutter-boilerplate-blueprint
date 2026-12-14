/// The changes init makes, computed in memory first so that missing paths,
/// bad encodings, malformed markers and bad JSON fail before the first write.
/// `dart:` only.
library;

import 'dart:convert';
import 'dart:io';

import 'app_id.dart';
import 'fs.dart';
import 'manifest.dart';
import 'markers.dart';
import 'options.dart';
import 'rename.dart';

const _kotlinRoot = 'android/app/src/main/kotlin';
const _androidManifest = 'android/app/src/main/AndroidManifest.xml';
const _appReadme = 'tool/app_readme.md';
const _envFiles = ['.env.staging', '.env.production'];
const _firebaseOptions = [
  'lib/firebase_options_staging.dart',
  'lib/firebase_options_production.dart',
];

/// A check failed, before any change ([InitPlan.prepare]) or during them.
class InitFailure implements Exception {
  InitFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Every write, move and deletion init performs.
class InitPlan {
  InitPlan._(
    this.options,
    this.writes,
    this.readme,
    this.removals, {
    required this.hadGit,
  });

  /// Reads the tree and computes all new file contents without writing.
  /// Throws [InitFailure] when the tree does not match the manifest.
  factory InitPlan.prepare(InitOptions options) {
    final disabled = options.disabled;
    final featurePaths = [for (final f in disabled) ...featureRules[f]!.paths];

    final required = [
      ...featurePaths,
      ...blueprintOnlyPaths,
      _appReadme,
      for (final env in _envFiles) '$env.example',
      '${kotlinDir('com.example', fixedName)}/MainActivity.kt',
      if (disabled.contains(Feature.functions)) 'firebase.json',
      if (options.sharedAppId) ...[gradlePath, pbxprojPath],
    ];
    final missing = required.where((p) => !pathExists(p)).toList();
    if (missing.isNotEmpty) {
      throw InitFailure(
        'These paths are missing, so nothing was changed:\n'
        '${missing.map((p) => '  $p').join('\n')}',
      );
    }

    final removals = [
      ...featurePaths,
      ...featurePaths.map(testMirror).nonNulls.where(pathExists),
      ...blueprintOnlyPaths,
    ];
    // Every known marker is checked for balance, so a malformed block fails
    // here even for a kept feature; only the stripped ones change the text.
    final stripped = {
      for (final f in disabled) ...featureRules[f]!.markers,
      'BLUEPRINT',
    };
    final checked = {
      for (final rule in featureRules.values) ...rule.markers,
      ...stripped,
    };

    final writes = <String, String>{};
    String? readme;
    for (final path in listFiles(skipDirs)) {
      // README.md is replaced, removals are deleted and tool/ is deleted, so
      // none of them is rewritten; tool/app_readme.md becomes README.md.
      if (!isTextFile(path) || path == 'README.md') continue;
      if (removals.any((r) => isUnder(path, r))) continue;
      if (isUnder(path, 'tool') && path != _appReadme) continue;

      final original =
          readUtf8OrNull(path) ??
          (throw InitFailure('$path is not valid UTF-8; nothing was changed.'));
      var text = original;
      if (options.sharedAppId && (path == gradlePath || path == pbxprojPath)) {
        try {
          text = path == gradlePath
              ? shareAppIdInGradle(text)
              : shareAppIdInPbxproj(text);
        } on AppIdException catch (e) {
          throw InitFailure('$path: ${e.message}; nothing was changed.');
        }
      }
      for (final m in markerNames(original)) {
        if (!knownMarkers.contains(m.name)) {
          throw InitFailure(
            '$path:${m.line}: unknown marker ${m.name}; nothing was changed.',
          );
        }
      }
      text = renameText(text, options);
      try {
        for (final marker in checked) {
          final result = stripBlocks(text, marker);
          if (stripped.contains(marker)) text = result;
        }
      } on MarkerException catch (e) {
        throw InitFailure('$path: ${e.message}; nothing was changed.');
      }
      text = stripMarkerLines(text);
      text = stripReleaseMarkers(text);
      if (path == 'firebase.json' && disabled.contains(Feature.functions)) {
        text = dropFunctions(text);
      }
      if (path.startsWith('lib/l10n/') && path.endsWith('.arb')) {
        final prefixes = [
          for (final f in disabled) ...featureRules[f]!.arbKeyPrefixes,
        ];
        if (prefixes.isNotEmpty) {
          text = dropArbKeys(text, prefixes, path: path);
        }
      }
      if (path == pbxprojPath && disabled.contains(Feature.ads)) {
        text = dropBuildPhase(text, id: _admobPhaseId, name: _admobPhaseName);
      }
      if (path == pbxprojPath && disabled.contains(Feature.crashlytics)) {
        text = dropBuildPhase(
          text,
          id: _crashlyticsPhaseId,
          name: _crashlyticsPhaseName,
        );
      }
      if (path == _androidManifest &&
          disabled.contains(Feature.ads) &&
          !disabled.contains(Feature.firebaseAnalytics)) {
        text = removeAdIdPermission(text);
      }

      if (path == _appReadme) {
        readme = text;
      } else if (text != original) {
        writes[path] = text;
      }
    }

    return InitPlan._(
      options,
      writes,
      readme!,
      removals,
      hadGit: pathExists('.git'),
    );
  }

  final InitOptions options;

  /// New contents of each changed text file.
  final Map<String, String> writes;

  /// Renamed and stripped `tool/app_readme.md`, written over `README.md`.
  final String readme;

  /// Feature paths, existing test mirrors and blueprint-only paths.
  final List<String> removals;

  /// Whether `.git` existed before init (a clone or "Use this template").
  final bool hadGit;

  /// Applies the plan in spec order, ending with the deletion of `tool/`.
  void apply() {
    writes.forEach((path, text) => File(path).writeAsStringSync(text));

    final oldDir = kotlinDir('com.example', fixedName);
    final newDir = kotlinDir(options.org, options.name);
    if (newDir != oldDir) {
      moveFile('$oldDir/MainActivity.kt', '$newDir/MainActivity.kt');
      removeEmptyDirs(oldDir, _kotlinRoot);
    }

    removals.forEach(deletePath);
    File('README.md').writeAsStringSync(readme);

    for (final env in _envFiles) {
      if (!pathExists(env)) File('$env.example').copySync(env);
    }

    if (!hadGit) _gitInit();

    deletePath('tool');

    if (hadGit) _untrackFirebaseOptions();
  }
}

/// `path: value` for every fixed value or marker line left in a UTF-8 file.
List<String> scanLeftovers(InitOptions options) {
  final hits = <String>[];
  for (final path in listFiles(skipDirs)) {
    final text = readUtf8OrNull(path);
    if (text == null) continue;
    for (final value in findLeftovers(text, options)) {
      hits.add('$path: $value');
    }
    for (final line in text.split('\n')) {
      if (hasMarkerLines(line)) hits.add('$path: ${line.trim()}');
    }
  }
  return hits;
}

/// The fixed pbxproj object ID and name of the "Set AdMob App ID" phase.
const _admobPhaseId = 'A0D31F0E2F5C4B7A00ADB0B1';
const _admobPhaseName = 'Set AdMob App ID';

/// The fixed pbxproj object ID and name of the Crashlytics symbols phase.
const _crashlyticsPhaseId = 'C4A5B1E02F5C4B7A00C4A5B1';
const _crashlyticsPhaseName = 'Upload Crashlytics Symbols';

/// Removes the build phase [id] named [name] from the pbxproj [text]: its
/// entry in the target's `buildPhases` list and its object block. The
/// pbxproj cannot hold markers because Xcode rewrites it.
String dropBuildPhase(
  String text, {
  required String id,
  required String name,
}) => text
    .replaceAll(
      RegExp(
        '^[ \\t]*$id /\\* ${RegExp.escape(name)} \\*/,[ \\t]*\\r?\\n',
        multiLine: true,
      ),
      '',
    )
    .replaceAll(
      RegExp(
        '^\\t\\t$id /\\* ${RegExp.escape(name)} \\*/ = \\{.*?^\\t\\t\\};[ \\t]*\\r?\\n',
        multiLine: true,
        dotAll: true,
      ),
      '',
    );

const _toolsNamespace = 'xmlns:tools="http://schemas.android.com/tools"';
const _adIdRemoval =
    '<uses-permission android:name="com.google.android.gms.permission.AD_ID" '
    'tools:node="remove"/>';

/// Matches an AD_ID `<uses-permission>` that already has `tools:node="remove"`,
/// whatever its attribute order or spacing.
final _existingAdIdRemoval = RegExp(
  r'<uses-permission\b(?=[^>]*android:name="com\.google\.android\.gms\.permission\.AD_ID")'
  r'(?=[^>]*tools:node="remove")[^>]*>',
);

/// Adds `tools:node="remove"` for the AD_ID permission as the first child of
/// `<manifest>` in the AndroidManifest [manifest] (and the `tools` namespace
/// when missing), so a merged library cannot add it back. Idempotent; keeps
/// the file's line endings. A manifest with no `<manifest>` element that can
/// hold children is returned unchanged.
String removeAdIdPermission(String manifest) {
  if (_existingAdIdRemoval.hasMatch(manifest)) return manifest;
  final tag = RegExp(r'<manifest\b[^>]*>').firstMatch(manifest);
  if (tag == null || tag[0]!.endsWith('/>')) return manifest;
  var open = tag[0]!;
  if (!open.contains('xmlns:tools=')) {
    open = '${open.substring(0, open.length - 1)} $_toolsNamespace>';
  }
  final next = RegExp(r'(\r?\n)([ \t]*)').matchAsPrefix(manifest, tag.end);
  final newline = next?[1] ?? (manifest.contains('\r\n') ? '\r\n' : '\n');
  final indent = next?[2] ?? '    ';
  return '${manifest.substring(0, tag.start)}$open$newline$indent$_adIdRemoval'
      '${manifest.substring(tag.end)}';
}

/// Removes the `functions` key and `emulators.functions` from the
/// `firebase.json` [text]. Throws [InitFailure] when it is not a JSON object.
String dropFunctions(String text) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException catch (e) {
    throw InitFailure('firebase.json: ${e.message}; nothing was changed.');
  }
  if (json is! Map<String, dynamic>) {
    throw InitFailure(
      'firebase.json is not a JSON object; nothing was changed.',
    );
  }
  json.remove('functions');
  final emulators = json['emulators'];
  if (emulators is Map<String, dynamic>) emulators.remove('functions');
  return '${const JsonEncoder.withIndent('  ').convert(json)}\n';
}

/// Removes every key of the ARB [text] that equals one of [prefixes] or
/// starts with one followed by an uppercase ASCII letter, together with its
/// `@key` metadata. Throws [InitFailure], naming [path], when it is not a
/// JSON object.
String dropArbKeys(
  String text,
  List<String> prefixes, {
  String path = 'ARB file',
}) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException catch (e) {
    throw InitFailure('$path: ${e.message}; nothing was changed.');
  }
  if (json is! Map<String, dynamic>) {
    throw InitFailure('$path is not a JSON object; nothing was changed.');
  }
  bool matches(String key) {
    final name = key.startsWith('@') && !key.startsWith('@@')
        ? key.substring(1)
        : key;
    return prefixes.any((p) {
      if (name == p) return true;
      if (!name.startsWith(p) || name.length == p.length) return false;
      final c = name.codeUnitAt(p.length);
      return c >= 0x41 && c <= 0x5A;
    });
  }

  json.removeWhere((key, _) => matches(key));
  return '${const JsonEncoder.withIndent('  ').convert(json)}\n';
}

void _gitInit() {
  try {
    var result = Process.runSync('git', ['init', '--quiet', '-b', 'main']);
    // `-b` needs git 2.28 or later.
    if (result.exitCode != 0) {
      result = Process.runSync('git', ['init', '--quiet']);
    }
    if (result.exitCode != 0) {
      stderr.writeln('Warning: git init failed: ${result.stderr}'.trim());
    }
  } on ProcessException {
    stderr.writeln('Warning: git not found; run `git init` yourself.');
  }
}

/// The blueprint tracks the Firebase options stubs, but they are gitignored
/// in your app: `flutterfire configure` writes your Firebase config there.
/// The files stay on disk.
void _untrackFirebaseOptions() {
  final args = ['rm', '--cached', '--quiet', '--ignore-unmatch'];
  try {
    final result = Process.runSync('git', [...args, ..._firebaseOptions]);
    if (result.exitCode != 0) {
      stderr.writeln('Warning: git rm failed: ${result.stderr}'.trim());
      return;
    }
    stdout.writeln(
      'Untracked lib/firebase_options_*.dart (kept on disk): they are '
      'gitignored because flutterfire configure writes your Firebase config '
      'into them.',
    );
  } on ProcessException {
    stderr.writeln(
      'Warning: git not found; run `git rm --cached '
      '${_firebaseOptions.join(' ')}` yourself.',
    );
  }
}
