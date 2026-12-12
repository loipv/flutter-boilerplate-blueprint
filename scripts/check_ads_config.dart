import 'dart:io';

enum Severity { error, warning }

typedef Finding = ({Severity severity, String message});

const _googleSamplePrefix = 'ca-app-pub-3940256099942544';

const _unitKeys = {
  'Android': [
    'ADMOB_BANNER_ANDROID',
    'ADMOB_INTERSTITIAL_ANDROID',
    'ADMOB_REWARDED_ANDROID',
    'ADMOB_APP_OPEN_ANDROID',
  ],
  'iOS': [
    'ADMOB_BANNER_IOS',
    'ADMOB_INTERSTITIAL_IOS',
    'ADMOB_REWARDED_IOS',
    'ADMOB_APP_OPEN_IOS',
  ],
};

/// The env file a production build reads: the same first-existing choice as
/// the Makefile (`.env.production`, then `.env`). Null when neither exists.
/// The same rule lives in the Makefile `dart_defines`,
/// `android/app/build.gradle.kts` and the "Set AdMob App ID" phase in
/// `ios/Runner.xcodeproj/project.pbxproj`.
String? pickEnvFile(bool Function(String path) exists) {
  for (final path in const ['.env.production', '.env']) {
    if (exists(path)) return path;
  }
  return null;
}

/// Parses `KEY=VALUE` lines; `#` comments and blank lines are ignored and an
/// empty value is kept as `''`.
Map<String, String> parseEnv(String text) {
  final env = <String, String>{};
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final eq = line.indexOf('=');
    if (eq <= 0) continue;
    env[line.substring(0, eq).trim()] = line.substring(eq + 1).trim();
  }
  return env;
}

final _appIdPattern = RegExp(r'^ca-app-pub-\d{16}~\d{10}$');

const _appIdKeys = {
  'Android': 'ADMOB_APP_ID_ANDROID',
  'iOS': 'ADMOB_APP_ID_IOS',
};

/// Checks the production AdMob configuration. Does nothing unless
/// `ADS_ENABLED` is `true`.
List<Finding> checkAdsConfig({required Map<String, String> env}) {
  if (env['ADS_ENABLED'] != 'true') return const [];
  final findings = <Finding>[];
  void error(String m) => findings.add((severity: Severity.error, message: m));
  void warn(String m) => findings.add((severity: Severity.warning, message: m));

  for (final entry in _appIdKeys.entries) {
    final key = entry.value;
    final id = env[key] ?? '';
    if (id.isEmpty) {
      error(
        '$key is blank in the env file; the ${entry.key} production build '
        "would ship Google's sample App ID.",
      );
    } else if (id.startsWith(_googleSamplePrefix)) {
      error("$key is Google's sample App ID ($id).");
    } else if (!_appIdPattern.hasMatch(id)) {
      error(
        '$key is not an App ID ($id); expected ca-app-pub-<16 digits>~<10 '
        'digits>. An ad unit ID has a / instead of the ~.',
      );
    }
  }

  for (final entry in _unitKeys.entries) {
    var blank = 0;
    for (final key in entry.value) {
      final value = env[key] ?? '';
      if (value.isEmpty) {
        blank++;
        warn('$key is blank; that ad format is off on ${entry.key}.');
      } else if (value.startsWith(_googleSamplePrefix)) {
        error('$key is a Google test ad unit ID ($value).');
      }
    }
    if (blank == entry.value.length) {
      warn(
        'All ${entry.key} ad unit IDs are blank; consider ADS_ENABLED=false '
        'for this build if you do not ship ads on ${entry.key}. A store app '
        'that never shows ads should be scaffolded with --no-ads.',
      );
    }
  }
  return findings;
}

void main() {
  final envPath = pickEnvFile((p) => File(p).existsSync());
  if (envPath == null) {
    stdout.writeln('No .env.production or .env found; skipping ads check.');
    return;
  }
  final env = parseEnv(File(envPath).readAsStringSync());
  if (env['ADS_ENABLED'] != 'true') {
    stdout.writeln('ADS_ENABLED is not true in $envPath; skipping ads check.');
    return;
  }
  stdout.writeln('Checking AdMob config from $envPath');
  final findings = checkAdsConfig(env: env);
  for (final f in findings) {
    final label = f.severity == Severity.error ? 'ERROR' : 'WARNING';
    stdout.writeln('$label: ${f.message}');
  }
  if (findings.any((f) => f.severity == Severity.error)) exit(1);
}
