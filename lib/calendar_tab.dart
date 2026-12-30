import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart' as app;
import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';

/// The calendar app on the signed-in mailbox's calendar. Another login starts
/// it again, so nothing of the last one is kept.
class CalendarTab extends StatelessWidget {
  const CalendarTab({
    super.key,
    required this.client,
    required this.login,
    required this.visible,
    this.reminders,
    this.openEvent,
  });

  final CalendarClient client;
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
            store: MailCalendarStore(client, authorization),
            theme: ThemeUtils.buildAppTheme(context),
            visible: visible,
            reminders: reminders,
            openEvent: openEvent,
          ),
  );
}

/// Keeps the calendar app's events on the mail server.
class MailCalendarStore implements app.CalendarStore {
  const MailCalendarStore(this._client, this._authorization);

  final CalendarClient _client;
  final String _authorization;

  @override
  Future<List<app.CalendarEntry>> events({
    required DateTime from,
    required DateTime to,
  }) => _reported(() async {
    final entries = await _client.events(_authorization, from: from, to: to);
    return [
      for (final entry in entries)
        app.CalendarEntry(
          id: entry.id,
          title: entry.title,
          notes: entry.notes,
          location: entry.location,
          start: entry.start,
          end: entry.end,
          allDay: entry.allDay,
          repeats: entry.repeats,
          seriesId: entry.seriesId,
          mine: entry.mine,
          answer: entry.answer,
          hasGuests: entry.hasGuests,
          cancelled: entry.cancelled,
          reminder: entry.reminder,
        ),
    ];
  });

  @override
  Future<void> add({
    required String title,
    required DateTime start,
    required DateTime end,
    required bool allDay,
    required String notes,
    required Duration? reminder,
  }) => _reported(
    () => _client.add(
      _authorization,
      title: title,
      start: start,
      end: end,
      allDay: allDay,
      notes: notes,
      reminder: reminder,
    ),
  );

  @override
  Future<void> update(
    String seriesId, {
    String? title,
    String? notes,
    ({DateTime start, DateTime end, bool allDay})? times,
    ({Duration? offset})? reminder,
  }) => _reported(
    () => _client.update(
      _authorization,
      seriesId,
      title: title,
      notes: notes,
      times: times,
      reminder: reminder,
    ),
  );

  @override
  Future<void> delete(String seriesId) =>
      _reported(() => _client.delete(_authorization, seriesId));

  @override
  Future<void> answer(String seriesId, String status) =>
      _reported(() => _client.respond(_authorization, seriesId, status));

  static Future<T> _reported<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on CalendarException catch (error) {
      throw app.CalendarFailure(error.reason);
    }
  }
}
