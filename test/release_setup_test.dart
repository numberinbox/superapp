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

  test(
    'both store builds send crash reports, and chat starts none of its own',
    () {
      for (final platform in ['android', 'ios']) {
        final lane = _read('$platform/fastlane/Fastfile');

        expect(lane, contains('mail/env.file'), reason: platform);
        expect(lane, contains('--dart-define=CRASH_REPORTS_DSN='));
        expect(lane, isNot(contains('--dart-define=SENTRY_DSN')));
      }
      expect(
        _read('mail/env.file'),
        matches(RegExp(r'^SENTRY_DSN=https://', multiLine: true)),
      );
    },
  );

  test('the signing and store logins can be tried without a build', () {
    for (final (platform, needed) in [
      ('android', ['sign(jar)', 'google_play_track_version_codes']),
      (
        'ios',
        [
          'sync_code_signing',
          'readonly: true',
          'latest_testflight_build_number',
        ],
      ),
    ]) {
      final lane = _read('$platform/fastlane/Fastfile');
      final start = lane.indexOf('lane :check');
      expect(start, isNot(-1), reason: platform);
      final check = lane.substring(start, lane.indexOf('\n  end', start));

      for (final call in needed) {
        expect(check, contains(call), reason: platform);
      }
      for (final call in ['flutter', 'build_app', 'upload_to']) {
        expect(check, isNot(contains(call)), reason: platform);
      }
    }
  });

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

  String androidLane(String name) {
    final file = _read('android/fastlane/Fastfile');
    final start = file.indexOf('lane :$name');
    expect(start, isNot(-1), reason: name);
    return file.substring(start, file.indexOf('\n  end', start));
  }

  test('Android builds without a store login, numbered by the caller', () {
    final build = androidLane('build');

    expect(build, contains('"flutter", "build", "appbundle"'));
    expect(build, contains('ENV.fetch("BUILD_NUMBER")'));
    for (final secret in ['PLAY_STORE', 'upload_to', 'sign(']) {
      expect(build, isNot(contains(secret)));
    }
  });

  test('Android signs the built bundle and sends it to the testing track', () {
    final release = androidLane('release');

    expect(release, contains('sign(BUNDLE)'));
    expect(release, contains('track: "alpha"'));
    expect(release, isNot(contains('flutter')));
    expect(
      release.indexOf('sign(BUNDLE)'),
      lessThan(release.indexOf('upload_to_play_store')),
    );
    // A check run signs a downloaded bundle too, and stops there.
    expect(androidLane('check'), contains('sign(BUNDLE) if'));
  });

  group('the release bundle built in this public repository', () {
    late final workflow = _read('.github/workflows/android-release.yml');

    test('is built for version tags only', () {
      expect(workflow, contains("tags: ['v*']"));
      for (final trigger in ['branches', 'pull_request', 'workflow_dispatch']) {
        expect(workflow, isNot(contains(trigger)));
      }
    });

    test('needs no secret', () {
      expect(workflow, isNot(contains('secrets.')));
      expect(workflow, isNot(contains('key.properties')));
      expect(workflow, contains('bundle exec fastlane build'));
    });

    test('is told every address and an always rising build number', () {
      for (final name in settings) {
        expect(workflow, contains('$name: http'));
      }
      expect(workflow, contains(r'$((100 + GITHUB_RUN_NUMBER))'));
    });

    test('is attested and kept with what reads its crashes', () {
      expect(workflow, contains('actions/attest-build-provenance@'));
      for (final path in [
        'bundle/release/app-release.aab',
        'mapping/release/mapping.txt',
        'symbols',
      ]) {
        expect(workflow, contains('build/app/outputs/$path'));
      }
    });

    test('pins every action to a commit', () {
      for (final use in RegExp(r'uses: (\S+)').allMatches(workflow)) {
        if (use[1]!.startsWith('./')) continue;
        expect(use[1], matches(r'@[0-9a-f]{40}$'));
      }
    });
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
