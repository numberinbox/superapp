import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/main.dart';
import 'package:twake_chat/config/app_config.dart';

void main() {
  test('chat notifications never go through the Twake gateway', () {
    useOurPushGateway();

    expect(AppConfig.pushNotificationsGatewayUrl, isNot(contains('twake')));
    expect(AppConfig.pushNotificationsAppId, 'com.numberinbox.app');
  });

  test('an iPhone registers under the entry that sets its alert', () {
    useOurPushGateway(isIOS: true);

    expect(AppConfig.pushNotificationsAppId, 'com.numberinbox.app.ios');
  });

  test('an iPhone starts Firebase before chat asks it for a token', () {
    expect(
      File('lib/main.dart').readAsStringSync(),
      contains('if (Platform.isIOS) await FcmConfiguration.initialize();'),
    );
  });

  test('a tapped iPhone notification reaches chat and shows it', () {
    final delegate = File('mail/ios/Runner/AppDelegate.swift')
        .readAsStringSync();

    // Firebase takes taps over while the plugins register.
    expect(
      delegate,
      matches(
        r'GeneratedPluginRegistrant\.register[^\n]*\n(\s*//[^\n]*\n)*'
        r'\s*UNUserNotificationCenter\.current\(\)\.delegate = self',
      ),
    );
    expect(delegate, contains('name: "twake_apn"'));
    expect(delegate, contains('userInfo["room_id"]'));
    expect(
      File('lib/main.dart').readAsStringSync(),
      contains('hostChatOpened = () => openTab.value = 1;'),
    );
  });

  test('chat uses the gateway the build names', () {
    const url = 'http://gateway/_matrix/push/v1/notify';

    useOurPushGateway(url: url);

    expect(AppConfig.pushNotificationsGatewayUrl, url);
  });
}
