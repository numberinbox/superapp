import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart'
    show reminderEventId;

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

/// Mail and chat also ask which notification started the app, and would take a
/// reminder for one of theirs: only [launchWithReminders] reports those.
abstract interface class ReminderLaunches {
  Future<NotificationAppLaunchDetails?> launchWithReminders();
}

NotificationAppLaunchDetails? _withoutReminder(
  NotificationAppLaunchDetails? launch,
) => reminderEventId(launch?.notificationResponse?.payload) == null
    ? launch
    : const NotificationAppLaunchDetails(false);

/// Mail and chat share the notification library, which keeps one tap handler:
/// whichever set up last would get the other's taps. This keeps both, and takes
/// the calendar's reminders for itself.
class SharedNotifications extends AndroidFlutterLocalNotificationsPlugin
    implements ReminderLaunches {
  SharedNotifications(this._onTap, {required this.onReminder});

  /// Told the event of a tapped reminder.
  final void Function(String eventId) onReminder;

  /// Told whose notification was tapped, even before that app listens.
  final void Function(bool isChat) _onTap;

  DidReceiveNotificationResponseCallback? _mail;
  DidReceiveNotificationResponseCallback? _chat;

  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async =>
      _withoutReminder(await launchWithReminders());

  @override
  Future<NotificationAppLaunchDetails?> launchWithReminders() =>
      super.getNotificationAppLaunchDetails();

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
    if (reminderEventId(response.payload) case final event?) {
      return onReminder(event);
    }
    final isChat = isChatNotification(response.payload);
    _onTap(isChat);
    (isChat ? _chat : _mail)?.call(response);
  }
}

/// The iPhone side of the same: only reminders are taken, the rest go on.
class SharedIosNotifications extends IOSFlutterLocalNotificationsPlugin
    implements ReminderLaunches {
  SharedIosNotifications(this._onReminder);

  final void Function(String eventId) _onReminder;

  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async =>
      _withoutReminder(await launchWithReminders());

  @override
  Future<NotificationAppLaunchDetails?> launchWithReminders() =>
      super.getNotificationAppLaunchDetails();

  @override
  Future<bool?> initialize(
    DarwinInitializationSettings initializationSettings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) => super.initialize(
    initializationSettings,
    onDidReceiveNotificationResponse: (response) {
      if (reminderEventId(response.payload) case final event?) {
        return _onReminder(event);
      }
      onDidReceiveNotificationResponse?.call(response);
    },
    onDidReceiveBackgroundNotificationResponse:
        onDidReceiveBackgroundNotificationResponse,
  );
}
