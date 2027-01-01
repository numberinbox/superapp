import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File('android/app/$path').readAsStringSync();

void main() {
  final manifest = _read('src/main/AndroidManifest.xml');

  test('installs as an update to the mail app', () {
    final id = RegExp(r'applicationId "([^"]+)"');

    expect(
      id.firstMatch(_read('build.gradle'))![1],
      id.firstMatch(
        File('mail/android/app/build.gradle').readAsStringSync(),
      )![1],
    );
  });

  test('is newer than every published mail app', () {
    final version = RegExp(
      r'^version: ([\d.]+)\+(\d+)$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!;

    // The last mail app build was 1.0.2 (17).
    expect(int.parse(version[2]!), greaterThan(17));
    expect(version[1], '1.2.0');
  });

  test('release builds are signed with the release key', () {
    final release = RegExp(r'release \{[^{}]*proguardFiles[^{}]*\}')
        .firstMatch(_read('build.gradle'))![0]!;

    expect(release, contains('signingConfig signingConfigs.release'));
    expect(release, isNot(contains('signingConfigs.debug')));
  });

  test('a build without the key is left unsigned', () {
    expect(
      _read('build.gradle'),
      contains(
        'signingConfig signingConfigs.release.storeFile ? '
        'signingConfigs.release : null',
      ),
    );
  });

  test('signing keys cannot be committed', () {
    final ignored = File('android/.gitignore').readAsLinesSync();

    expect(ignored, containsAll(['key.properties', '*.jks', '*.keystore']));
  });

  test('can ring a reminder on time, also after a restart', () {
    for (final entry in [
      'android.permission.SCHEDULE_EXACT_ALARM',
      'android.permission.RECEIVE_BOOT_COMPLETED',
      'com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver',
      'com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver',
      'android.intent.action.BOOT_COMPLETED',
      'android.intent.action.MY_PACKAGE_REPLACED',
    ]) {
      expect(manifest, contains(entry));
    }
    // Google Play allows it only to alarm clocks and calendars.
    expect(manifest, isNot(contains('USE_EXACT_ALARM')));
  });

  test('is called NumberInbox', () {
    expect(manifest, contains('android:label="@string/app_name"'));
  });

  test('uses the mail app Firebase project', () {
    expect(
      _read('google-services.json'),
      File('mail/android/app/google-services.json').readAsStringSync(),
    );
    for (final file in [
      'android/settings.gradle',
      'android/app/build.gradle',
    ]) {
      expect(
        File(file).readAsStringSync(),
        contains('com.google.gms.google-services'),
        reason: file,
      );
    }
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

  test('one receiver and one service sort mail and chat notifications', () {
    for (final (plugin, ours, kind) in [
      ('FlutterFirebaseMessagingReceiver', 'PushReceiver', 'receiver'),
      ('FlutterFirebaseMessagingService', 'PushService', 'service'),
    ]) {
      expect(
        manifest,
        matches(
          RegExp(
            '<$kind\\s+android:name="io.flutter.plugins.firebase.messaging.$plugin"'
            '\\s+tools:node="remove"',
          ),
        ),
      );
      expect(
        manifest,
        matches(
          RegExp('<$kind\\s+android:name="com.linagora.android.tmail.$ours"'),
        ),
      );
    }
  });

  // Chat asks for its notification token as soon as the app starts, before
  // mail would have started Firebase from Dart.
  test('Firebase starts with the app', () {
    expect(manifest, isNot(contains('FirebaseInitProvider')));
  });

  // 4.3.10, which mail uses, adds nothing to an app built with Android Gradle
  // plugin 8: mail never noticed, as it starts Firebase from Dart.
  test('the Firebase settings reach the built app', () {
    final version = RegExp(r'google-services" version "(\d+)\.(\d+)')
        .firstMatch(File('android/settings.gradle').readAsStringSync())!;

    expect([
      int.parse(version[1]!),
      int.parse(version[2]!),
    ], orderedEquals([4, 4]));
  });

  test('has the icon chat shows its notifications with', () {
    expect(
      _read('src/main/res/values/notification_icons.xml'),
      contains(
        '<drawable name="notifications_icon">@drawable/notification_icon</drawable>',
      ),
    );
  });

  test('has the ringtone and the decline button of calls', () {
    for (final file in ['call_ring.m4a']) {
      expect(
        File('android/app/src/main/res/raw/$file').readAsBytesSync(),
        File('chat/android/app/src/main/res/raw/$file').readAsBytesSync(),
      );
    }
    expect(_read('src/main/res/raw/keep.xml'), contains('@raw/call_ring'));
    expect(
      manifest,
      contains(
        'com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver',
      ),
    );
  });

  test('answers what chat asks of the call screen', () {
    final activity = File(
      'android/app/src/main/kotlin/com/linagora/android/tmail/CallScreen.kt',
    ).readAsStringSync();

    for (final name in [
      'app.twake.android.chat/call_screen',
      '"showWhenLocked"',
      '"unlock"',
      '"canUseFullScreenIntent"',
    ]) {
      expect(activity, contains(name));
    }
  });

  // As in chat: a call wakes the screen, and only the call itself then shows
  // over the lock screen.
  test('a call can wake the screen without showing the app over the lock', () {
    final activity = RegExp(
      r'<activity\s+android:name="com\.linagora\.android\.tmail\.MainActivity"[^>]*>',
    ).firstMatch(manifest)![0]!;

    expect(activity, contains('android:turnScreenOn="true"'));
    expect(activity, contains('android:showOnLockScreen="false"'));
    expect(
      File(
        'android/app/src/main/kotlin/com/linagora/android/tmail/MainActivity.kt',
      ).readAsStringSync(),
      contains('CallScreen.showWhenLocked(this, false)'),
    );
  });

  // Some Rust libraries publish signed builds: fetching them spares minutes.
  test('takes prebuilt Rust libraries where their authors publish them', () {
    expect(
      File('cargokit_options.yaml').readAsStringSync(),
      contains('use_precompiled_binaries: true'),
    );
  });

  // `git submodule update --remote` follows these.
  test('follows the main branch of each part', () {
    final branches = RegExp(r'branch = (\S+)')
        .allMatches(File('.gitmodules').readAsStringSync())
        .map((match) => match[1]);

    expect(branches, ['main', 'main', 'main', 'main']);
  });
}
