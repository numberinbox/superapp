import 'package:numberinbox_calendar/numberinbox_calendar.dart'
    show PlannedReminder, ReminderDevice;
import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';

/// Scheduled notifications in memory.
class FakeReminders implements ReminderDevice {
  final scheduled = <int, PlannedReminder>{};

  @override
  Future<List<int>> pending() async => [...scheduled.keys];

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);

  @override
  Future<void> schedule(PlannedReminder reminder) async =>
      scheduled[reminder.id] = reminder;

  @override
  Future<void> askForExactTiming() async {}
}

/// A calendar server in memory.
class FakeCalendar implements CalendarClient {
  final entries = <CalendarEntry>[];
  final logins = <String>[];
  final ranges = <(DateTime, DateTime)>[];
  bool fails = false;

  @override
  Future<List<CalendarEntry>> events(
    String authorization, {
    required DateTime from,
    required DateTime to,
  }) async {
    logins.add(authorization);
    ranges.add((from, to));
    if (fails) throw const CalendarException('http 500');
    return [...entries];
  }

  @override
  Future<void> add(
    String authorization, {
    required String title,
    required DateTime start,
    required DateTime end,
    bool allDay = false,
    String notes = '',
    Duration? reminder,
  }) async {
    if (fails) throw const CalendarException('overQuota');
    entries.add(
      entry(title, start, end, allDay: allDay, notes: notes, reminder: reminder),
    );
  }

  /// The reminder of each change that asked for one.
  final reminders = <(String, Duration?)>[];

  final updates =
      <
        (
          String,
          String,
          String?,
          String?,
          ({DateTime start, DateTime end, bool allDay})?,
        )
      >[];
  final deleted = <(String, String)>[];
  final responses = <(String, String, String)>[];

  @override
  Future<void> update(
    String authorization,
    String seriesId, {
    String? title,
    String? notes,
    ({DateTime start, DateTime end, bool allDay})? times,
    ({Duration? offset})? reminder,
  }) async {
    if (fails) throw const CalendarException('forbidden');
    if (reminder != null) reminders.add((seriesId, reminder.offset));
    updates.add((authorization, seriesId, title, notes, times));
  }

  @override
  Future<void> delete(String authorization, String seriesId) async {
    if (fails) throw const CalendarException('forbidden');
    deleted.add((authorization, seriesId));
  }

  @override
  Future<void> respond(
    String authorization,
    String seriesId,
    String status,
  ) async {
    if (fails) throw const CalendarException('forbidden');
    responses.add((authorization, seriesId, status));
  }

  @override
  Future<List<CalendarInvite>> parse(String authorization, String blobId) =>
      throw UnimplementedError();

  @override
  Future<void> answer(
    String authorization,
    CalendarInvite invite,
    String status,
  ) => throw UnimplementedError();
}

CalendarEntry entry(
  String title,
  DateTime start,
  DateTime end, {
  bool allDay = false,
  String notes = '',
  String location = '',
  String? seriesId,
  bool mine = false,
  String? answer,
  bool hasGuests = false,
  bool cancelled = false,
  Duration? reminder,
}) => CalendarEntry(
  id: title,
  title: title,
  notes: notes,
  location: location,
  start: start,
  end: end,
  allDay: allDay,
  repeats: false,
  seriesId: seriesId ?? title,
  mine: mine,
  answer: answer,
  hasGuests: hasGuests,
  cancelled: cancelled,
  reminder: reminder,
);
