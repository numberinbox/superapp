import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // firebase_messaging 17 asks Swift Package Manager for Firebase 13 while
  // firebase_core pins 12; CocoaPods takes both from firebase_core.
  test('iPhone builds use CocoaPods', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains(
        '\nflutter:\n  config:\n    enable-swift-package-manager: false\n',
      ),
    );
  });

  // The release runs under Bundler, which only knows fastlane: the runner's
  // CocoaPods fails to load there.
  test('the release runs CocoaPods outside Bundler', () {
    expect(
      File('ios/fastlane/Fastfile').readAsStringSync(),
      matches(
        RegExp(
          r'Bundler\.with_unbundled_env do\s+sh\("flutter", "build", "ios"',
        ),
      ),
    );
  });
}
