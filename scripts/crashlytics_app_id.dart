import 'dart:convert';
import 'dart:io';

/// The sole `client[].client_info.mobilesdk_app_id` of a google-services.json.
/// Throws [FormatException] on invalid JSON, no client, or more than one
/// client (a multi-client file needs the ID passed as `APP_ID=`).
String crashlyticsAppId(String googleServicesJson) {
  final Object? decoded;
  try {
    decoded = jsonDecode(googleServicesJson);
  } on FormatException catch (e) {
    throw FormatException(
      'google-services.json is not valid JSON: ${e.message}',
    );
  }
  final clients = decoded is Map ? decoded['client'] : null;
  final ids = <String>[
    if (clients is List)
      for (final c in clients)
        if (c is Map &&
            c['client_info'] is Map &&
            (c['client_info'] as Map)['mobilesdk_app_id'] is String)
          (c['client_info'] as Map)['mobilesdk_app_id'] as String,
  ];
  if (ids.isEmpty) {
    throw const FormatException(
      'No client[].client_info.mobilesdk_app_id in google-services.json.',
    );
  }
  if (ids.length > 1) {
    throw FormatException(
      'google-services.json has ${ids.length} clients (${ids.join(', ')}); '
      'pass the one to use as APP_ID=<id>.',
    );
  }
  return ids.single;
}

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln(
      'Usage: dart run scripts/crashlytics_app_id.dart <google-services.json>',
    );
    exit(64);
  }
  try {
    stdout.writeln(crashlyticsAppId(File(args[0]).readAsStringSync()));
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  } on FileSystemException catch (e) {
    stderr.writeln('Cannot read ${args[0]}: ${e.message}');
    exit(64);
  }
}
