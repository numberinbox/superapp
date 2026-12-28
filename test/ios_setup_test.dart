import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// iOS closes an app that asks for something it has no message for.
final _message = RegExp(
  r'<key>(NS\w+UsageDescription)</key>\s*<string>([^<]*)',
);

Map<String, String> _messages(String app) => {
  for (final found in _message.allMatches(
    File('${app}ios/Runner/Info.plist').readAsStringSync(),
  ))
    found[1]!: found[2]!,
};

String _read(String path) => File(path).readAsStringSync();

Set<String> _keys(String path) =>
    RegExp(r'<key>([^<]+)</key>')
        .allMatches(_read(path))
        .map((found) => found[1]!)
        .toSet();

Set<String> _strings(String path) =>
    RegExp(r'<string>([^<]+)</string>')
        .allMatches(_read(path))
        .map((found) => found[1]!)
        .toSet();

void main() {
  final messages = _messages('');
  final project = _read('ios/Runner.xcodeproj/project.pbxproj');

  group('takes over from the mail app', () {
    test('has its app ID', () {
      expect(
        'PRODUCT_BUNDLE_IDENTIFIER = com.numberinbox.app;'.allMatches(project),
        hasLength(3),
      );
    });

    test('has its Info.plist settings', () {
      final mail = _keys('mail/ios/Runner/Info.plist')
        // Would also take dark mode away from chat.
        ..remove('UIUserInterfaceStyle');

      expect(mail.difference(_keys('ios/Runner/Info.plist')), isEmpty);
    });

    test('opens the same links and wakes for the same reasons', () {
      final ours = _strings('ios/Runner/Info.plist');

      expect(
        ours,
        containsAll([
          r'ShareMedia-$(PRODUCT_BUNDLE_IDENTIFIER)',
          'numberinbox.mobile',
          'mailto',
          'fetch',
          'remote-notification',
          'audio',
        ]),
      );
    });

    test('has its entitlements', () {
      const mail = 'mail/ios/Runner/Runner.entitlements';
      const ours = 'ios/Runner/Runner.entitlements';

      expect(_keys(mail).difference(_keys(ours)), isEmpty);
      expect(_strings(mail).difference(_strings(ours)), isEmpty);
    });

    test('starts with its native code, icon and Firebase file', () {
      for (final file in [
        'Runner/AppDelegate.swift',
        'Runner/SceneDelegate.swift',
        'Runner/Assets.xcassets',
        'Runner/GoogleService-Info.plist',
        'Runner/PrivacyInfo.xcprivacy',
        'TwakeCore/Jmap/Model/NumberInboxPushPayload.swift',
      ]) {
        expect(
          File('mail/ios/$file').existsSync() ||
              Directory('mail/ios/$file').existsSync(),
          isTrue,
          reason: file,
        );
        expect(project, contains(file.split('/').last), reason: file);
      }
      expect(project, contains('../mail/ios'));
      expect(File('ios/Runner/AppDelegate.swift').existsSync(), isFalse);
      expect(File('ios/Runner/SceneDelegate.swift').existsSync(), isFalse);
    });

    test('ships its notification and share extensions', () {
      for (final id in ['TwakeMailNSE', 'NumberInboxShareExtension']) {
        expect(
          'PRODUCT_BUNDLE_IDENTIFIER = com.numberinbox.app.$id;'.allMatches(
            project,
          ),
          hasLength(3),
          reason: id,
        );
      }
      expect(project, contains('name = "Embed App Extensions";'));
      // Apple refuses an extension whose version differs from its app.
      expect(
        r'MARKETING_VERSION = "$(FLUTTER_BUILD_NAME)";'.allMatches(project),
        hasLength(6),
      );
      final podfile = _read('ios/Podfile');
      expect(podfile, contains("target 'TwakeMailNSE'"));
      expect(podfile, contains("target 'TeamMailShareExtension'"));
    });
  });

  test('explains everything mail and chat ask for', () {
    final asked = {..._messages('mail/').keys, ..._messages('chat/').keys}
      // Chat has these too, but iOS 15 and later never read them.
      ..remove('NSCarrierUsageDescription')
      ..remove('NSBluetoothPeripheralUsageDescription');

    expect(asked, isNotEmpty);
    expect(asked.difference(messages.keys.toSet()), isEmpty);
  });

  test('speaks as NumberInbox', () {
    expect(messages.values.where((text) => text.contains('Twake')), isEmpty);
  });

  // A permission the Podfile does not switch on is refused without asking.
  test('switches on every permission mail and chat switch on', () {
    Set<String> on(String app) =>
        RegExp(r"^\s*'(PERMISSION_\w+)=1'", multiLine: true)
            .allMatches(File('${app}ios/Podfile').readAsStringSync())
            .map((found) => found[1]!)
            .toSet();
    final needed = {...on('mail/'), ...on('chat/')};

    expect(needed, contains('PERMISSION_CONTACTS'));
    expect(needed.difference(on('')), isEmpty);
  });

  test('keeps call audio going in the background', () {
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      matches(
        r'<key>UIBackgroundModes</key>\s*<array>\s*<string>audio</string>',
      ),
    );
  });

  // Without the entitlement iOS refuses every keychain call of both apps.
  test('may use the keychain group mail and chat share', () {
    String read(String path) => File(path).readAsStringSync();
    final team = RegExp(r'DEVELOPMENT_TEAM = (\w+);')
        .firstMatch(read('mail/ios/Runner.xcodeproj/project.pbxproj'))![1]!;

    expect(
      read('ios/Runner/Runner.entitlements'),
      contains(r'$(AppIdentifierPrefix)com.numberinbox.ios.shared'),
    );
    expect(
      'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'.allMatches(
        project,
      ),
      hasLength(3),
    );
    // The app and its two extensions, in each of the three build types.
    expect('DEVELOPMENT_TEAM = $team;'.allMatches(project), hasLength(9));
    expect(
      read('lib/main.dart'),
      contains('hostKeychainGroup = AppConfig.iOSKeychainSharingGroupId;'),
    );
  });
}
