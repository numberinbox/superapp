import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File('android/app/$path').readAsStringSync();

void main() {
  final manifest = _read('src/main/AndroidManifest.xml');

  test('installs next to the mail app instead of replacing it', () {
    expect(
      _read('build.gradle'),
      contains('applicationId "com.numberinbox.superapptrial"'),
    );
  });

  test('may ask for contacts', () {
    expect(manifest, contains('android.permission.READ_CONTACTS'));
  });

  test('may use what chat asks for on newer phones', () {
    for (final permission in [
      'READ_MEDIA_IMAGES',
      'READ_MEDIA_VIDEO',
      'BLUETOOTH_CONNECT',
      'USE_FULL_SCREEN_INTENT',
    ]) {
      expect(manifest, contains('"android.permission.$permission"'));
    }
  });

  test('plain-text traffic is a debug-only, local-only setting', () {
    for (final file in [manifest, _read('src/profile/AndroidManifest.xml')]) {
      expect(file, isNot(contains('usesCleartextTraffic')));
      expect(file, isNot(contains('networkSecurityConfig')));
    }
    final debug = _read('src/debug/res/xml/network_security_config.xml');
    final hosts = RegExp(r'<domain [^>]*>([^<]+)<')
        .allMatches(debug)
        .map((m) => m[1]);
    expect(hosts, ['10.0.2.2', 'localhost', '127.0.0.1']);
    expect(debug, isNot(contains('<base-config')));
  });

  test('app data stays out of cloud backups', () {
    expect(manifest, contains('android:allowBackup="false"'));
  });
}
