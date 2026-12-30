// Google Play refuses an upload that asks for a permission it was not told
// about, and says so only after the whole release build. This fails in CI.
import 'dart:io';

/// Declared in Play Console, under App content.
const declared = [
  'READ_MEDIA_IMAGES',
  'READ_MEDIA_VIDEO',
  'USE_FULL_SCREEN_INTENT',
];

/// Permissions that need a declaration, as do foreground service types.
const _needsDeclaration = [
  'ACCESS_BACKGROUND_LOCATION',
  'BIND_ACCESSIBILITY_SERVICE',
  'BIND_VPN_SERVICE',
  'MANAGE_EXTERNAL_STORAGE',
  'PROCESS_OUTGOING_CALLS',
  'QUERY_ALL_PACKAGES',
  'READ_CALL_LOG',
  'READ_SMS',
  'RECEIVE_MMS',
  'RECEIVE_SMS',
  'RECEIVE_WAP_PUSH',
  'REQUEST_INSTALL_PACKAGES',
  'SEND_SMS',
  'USE_EXACT_ALARM',
  'WRITE_CALL_LOG',
  ...declared,
];

/// The permissions in [manifest] that Play Console still has to be told about.
List<String> undeclared(String manifest) =>
    RegExp(r'<uses-permission[^>]*>')
        .allMatches(manifest)
        .map((match) => match[0]!)
        .where((tag) => !tag.contains('tools:node="remove"'))
        .map(
          (tag) =>
              RegExp(r'android:name="android\.permission\.(\w+)"')
                  .firstMatch(tag)?[1],
        )
        .nonNulls
        .where(
          (name) =>
              !declared.contains(name) &&
              (_needsDeclaration.contains(name) ||
                  name.startsWith('FOREGROUND_SERVICE_')),
        )
        .toSet()
        .toList()
      ..sort();

void main(List<String> paths) {
  final missing = undeclared(File(paths.single).readAsStringSync());
  if (missing.isEmpty) return;
  stderr.writeln(
    'Declare these in Play Console first, then add them to `declared` in '
    'tool/check_permissions.dart: ${missing.join(', ')}',
  );
  exitCode = 1;
}
