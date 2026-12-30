import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // firebase_messaging 17 asks Swift Package Manager for Firebase 13 while
  // firebase_core pins 12; CocoaPods takes both from firebase_core.
  test('iPhone builds use CocoaPods', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('\nflutter:\n  config:\n    enable-swift-package-manager: false\n'),
    );
  });
}
