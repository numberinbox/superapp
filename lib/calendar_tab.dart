import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart' as app;
import 'package:superapp/calendar_phone_book.dart';
import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';

/// The calendar app on the signed-in mailbox's calendar. Another login starts
/// it again, so nothing of the last one is kept.
class CalendarTab extends StatelessWidget {
  const CalendarTab({
    super.key,
    required this.store,
    required this.login,
    required this.visible,
    this.reminders,
    this.openEvent,
    this.newTask,
    this.onDraftClosed,
    this.openLink,
  });

  /// A task to fill in, from an email or a chat message.
  final ValueNotifier<app.TaskDraft?>? newTask;
  final VoidCallback? onDraftClosed;

  /// Opens what a task came from; false when it is gone.
  final Future<bool> Function(String link)? openLink;

  /// The calendar of a login.
  final app.CalendarStore Function(String login) store;
  final ValueListenable<String?> login;
  final bool visible;
  final app.ReminderKeeper? reminders;

  /// The event of a tapped reminder.
  final ValueNotifier<String?>? openEvent;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: login,
    builder: (context, authorization, _) => authorization == null
        ? const SizedBox.shrink()
        : app.CalendarApp(
            key: ValueKey(authorization),
            store: store(authorization),
            theme: ThemeUtils.buildAppTheme(context),
            visible: visible,
            reminders: reminders,
            openEvent: openEvent,
            newTask: newTask,
            onDraftClosed: onDraftClosed,
            openLink: openLink,
            phoneBook: const CalendarPhoneBook(),
          ),
  );
}

/// The calendar of the mailbox [login] opens, over the connection mail uses.
app.CalendarStore mailCalendarStore(CalendarClient client, String login) =>
    app.JmapCalendarStore(
      calls: (calls) => _reported(() => client.send(login, calls)),
      address: () => _reported(() => client.address(login)),
      answerMeeting: (seriesId, status) =>
          _reported(() => client.respond(login, seriesId, status)),
    );

Future<T> _reported<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on CalendarException catch (error) {
    throw app.CalendarFailure(error.reason);
  }
}
