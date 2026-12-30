import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/notification_taps.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final chat = jsonEncode({'room_id': '!room:server', 'event_id': r'$event'});
  final mail = jsonEncode({'niVersion': 1, 'niAccountId': 'a', 'emailId': 'e'});
  late List<String> reached;
  late SharedNotifications notifications;

  Future<void> tap(String payload) =>
      binding.defaultBinaryMessenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(
          MethodCall('didReceiveNotificationResponse', {
            'notificationId': 1,
            'actionId': null,
            'input': null,
            'payload': payload,
            'notificationResponseType': 0,
          }),
        ),
        (_) {},
      );

  Future<void> initialize(String icon, String name) => notifications.initialize(
    AndroidInitializationSettings(icon),
    onDidReceiveNotificationResponse: (_) => reached.add(name),
  );

  setUp(() {
    reached = [];
    notifications = SharedNotifications(
      (isChat) => reached.add(isChat ? 'chat tab' : 'mail tab'),
      onReminder: (event) => reached.add('event $event'),
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _channel,
      (_) async => true,
    );
  });

  test('each app gets the taps on its own notifications', () async {
    // Chat sets up last, which used to give it mail's taps too.
    await initialize('notification_icon', 'mail');
    await initialize('notifications_icon', 'chat');

    await tap(mail);
    await tap(chat);

    expect(reached, ['mail tab', 'mail', 'chat tab', 'chat']);
  });

  test('a tap opens its tab even before that app listens', () async {
    await initialize('notification_icon', 'mail');

    await tap(chat);

    expect(reached, ['chat tab']);
  });

  test('a tapped reminder goes to the calendar, not to mail or chat', () async {
    await initialize('notification_icon', 'mail');
    await initialize('notifications_icon', 'chat');

    await tap(jsonEncode({'calendar_event': 'e1'}));

    expect(reached, ['event e1']);
  });

  test('on iPhone too', () async {
    final ios = SharedIosNotifications(
      (event) => reached.add('event $event'),
    );
    await ios.initialize(
      const DarwinInitializationSettings(),
      onDidReceiveNotificationResponse: (_) => reached.add('mail'),
    );

    await tap(jsonEncode({'calendar_event': 'e1'}));
    await tap(mail);

    expect(reached, ['event e1', 'mail']);
  });

  test('a generic mail notification is mail', () {
    expect(isChatNotification('{"emailId":"e"}'), isFalse);
    expect(isChatNotification(null), isFalse);
    expect(isChatNotification('not json'), isFalse);
  });
}
