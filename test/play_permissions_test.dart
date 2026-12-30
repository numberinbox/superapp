import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/check_permissions.dart';

String _manifest(Iterable<String> permissions) => permissions
    .map((name) => '<uses-permission android:name="android.permission.$name"/>')
    .join('\n');

void main() {
  test('passes what Google Play was already told about', () {
    expect(undeclared(_manifest([...declared, 'INTERNET', 'CAMERA'])), isEmpty);
  });

  test('names a permission Google Play still has to be told about', () {
    expect(
      undeclared(
        _manifest(['QUERY_ALL_PACKAGES', 'FOREGROUND_SERVICE_CAMERA']),
      ),
      ['FOREGROUND_SERVICE_CAMERA', 'QUERY_ALL_PACKAGES'],
    );
  });

  test('ignores a permission the app takes out of a library', () {
    expect(
      undeclared(
        '<uses-permission\n android:name="android.permission.SEND_SMS"\n'
        ' tools:node="remove" />',
      ),
      isEmpty,
    );
  });

  test('does not mistake the plain foreground service for a declared type', () {
    expect(undeclared(_manifest(['FOREGROUND_SERVICE'])), isEmpty);
  });

  test('the app asks for nothing Google Play has not been told about', () {
    expect(
      undeclared(
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      ),
      isEmpty,
    );
  });

  test('CI also checks the manifest with what libraries add', () {
    expect(
      File('.github/workflows/ci.yml').readAsStringSync(),
      contains('dart tool/check_permissions.dart build/app/'),
    );
  });
}
