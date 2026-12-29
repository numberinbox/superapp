import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// The store release runs `bundle exec fastlane release` in android/ and ios/.
void main() {
  const settings = [
    'SERVER_URL',
    'JMAP_BASE_URL',
    'API_BASE_URL',
    'PUSH_NOTIFICATIONS_GATEWAY_URL',
  ];

  for (final platform in ['android', 'ios']) {
    group(platform, () {
      final lane = _read('$platform/fastlane/Fastfile');

      test('can run fastlane', () {
        expect(_read('$platform/Gemfile'), contains('gem "fastlane"'));
        expect(lane, contains('lane :release'));
      });

      test('keeps the store identity of the mail app', () {
        for (final file in ['Appfile', if (platform == 'ios') 'Matchfile']) {
          expect(
            _read('$platform/fastlane/$file'),
            _read('mail/$platform/fastlane/$file'),
          );
        }
      });

      test('refuses to build without every address, and passes each on', () {
        for (final name in settings) {
          expect(lane, contains(name));
        }
        expect(lane, contains('ENV.fetch(name)'));
        expect(lane, contains('--dart-define='));
      });

      test('takes the version from this app, not from mail', () {
        expect(lane, contains('File.expand_path("../..", __dir__)'));
        expect(lane, isNot(contains('mail/pubspec')));
      });
    });
  }

  test('Rust targets are installed before the build needs them', () {
    // Left to the build, two plugins install the same one at once and fail.
    const targets = {
      'android': [
        'aarch64-linux-android',
        'armv7-linux-androideabi',
        'x86_64-linux-android',
      ],
      'ios': ['aarch64-apple-ios'],
    };
    for (final MapEntry(key: platform, value: names) in targets.entries) {
      final lane = _read('$platform/fastlane/Fastfile');
      final install = lane.indexOf(
        'sh("rustup", "target", "add", "--toolchain", "stable"',
      );

      expect(install, isNot(-1), reason: platform);
      expect(install, lessThan(lane.indexOf('"flutter", "build"')));
      for (final name in names) {
        expect(lane, contains(name), reason: platform);
      }
    }
  });

  test('Android goes to the testing track with an unused version code', () {
    final lane = _read('android/fastlane/Fastfile');

    expect(lane, contains('track = "alpha"'));
    expect(lane, contains('%w[internal alpha beta production]'));
  });

  test('iPhone signs the app and both extensions as mail does', () {
    final mail = _read('mail/ios/fastlane/Fastfile');
    final lane = _read('ios/fastlane/Fastfile');
    final signed = RegExp(r'"(\w+)" => "(com\.numberinbox\.app[\w.]*)"');

    expect(
      signed.allMatches(lane).map((match) => match[0]),
      signed.allMatches(mail).map((match) => match[0]),
    );
    expect(signed.allMatches(lane), hasLength(3));
    expect(lane, contains('upload_to_testflight'));
  });
}
