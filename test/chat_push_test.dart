import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/main.dart';
import 'package:twake_chat/config/app_config.dart';

void main() {
  test('chat notifications never go through the Twake gateway', () {
    useOurPushGateway();

    expect(AppConfig.pushNotificationsGatewayUrl, isNot(contains('twake')));
    expect(AppConfig.pushNotificationsAppId, 'com.numberinbox.app');
  });

  test('chat uses the gateway the build names', () {
    const url = 'http://gateway/_matrix/push/v1/notify';

    useOurPushGateway(url: url);

    expect(AppConfig.pushNotificationsGatewayUrl, url);
  });
}
