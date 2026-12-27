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

void main() {
  final messages = _messages('');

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
    Set<String> on(String app) => RegExp(r"^\s*'(PERMISSION_\w+)=1'", multiLine: true)
        .allMatches(File('${app}ios/Podfile').readAsStringSync())
        .map((found) => found[1]!)
        .toSet();
    final needed = {...on('mail/'), ...on('chat/')};

    expect(needed, contains('PERMISSION_CONTACTS'));
    expect(needed.difference(on('')), isEmpty);
  });

  // Without the entitlement iOS refuses every keychain call of both apps.
  test('may use the keychain group mail and chat share', () {
    String read(String path) => File(path).readAsStringSync();
    final team = RegExp(r'DEVELOPMENT_TEAM = (\w+);')
        .firstMatch(read('mail/ios/Runner.xcodeproj/project.pbxproj'))![1]!;
    final project = read('ios/Runner.xcodeproj/project.pbxproj');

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
    expect('DEVELOPMENT_TEAM = $team;'.allMatches(project), hasLength(3));
    expect(
      read('lib/main.dart'),
      contains('hostKeychainGroup = AppConfig.iOSKeychainSharingGroupId;'),
    );
  });
}
