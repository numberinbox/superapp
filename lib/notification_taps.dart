import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Whether a notification is chat's: its data names the room.
bool isChatNotification(String? payload) {
  if (payload == null) return false;
  try {
    final data = jsonDecode(payload);
    return data is Map && data.containsKey('room_id');
  } on FormatException {
    return false;
  }
}

/// Mail and chat share the notification library, which keeps one tap handler:
/// whichever set up last would get the other's taps. This keeps both.
class SharedNotifications extends AndroidFlutterLocalNotificationsPlugin {
  SharedNotifications(this._onTap);

  /// Told whose notification was tapped, even before that app listens.
  final void Function(bool isChat) _onTap;

  DidReceiveNotificationResponseCallback? _mail;
  DidReceiveNotificationResponseCallback? _chat;

  @override
  Future<bool> initialize(
    AndroidInitializationSettings initializationSettings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) {
    // Told apart by the icon each app sets up with.
    if (initializationSettings.defaultIcon == 'notifications_icon') {
      _chat = onDidReceiveNotificationResponse;
    } else {
      _mail = onDidReceiveNotificationResponse;
    }
    return super.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _tapped,
      onDidReceiveBackgroundNotificationResponse:
          onDidReceiveBackgroundNotificationResponse,
    );
  }

  void _tapped(NotificationResponse response) {
    final isChat = isChatNotification(response.payload);
    _onTap(isChat);
    (isChat ? _chat : _mail)?.call(response);
  }
}
