import 'package:numberinbox_calendar/numberinbox_calendar.dart';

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

/// A calendar in memory, for whichever login opens it.
class FakeCalendar implements CalendarStore {
  final entries = <CalendarEntry>[];
  final logins = <String>[];
  final taskList = <CalendarTask>[];
  bool fails = false;
  String _login = '';

  CalendarStore call(String login) {
    _login = login;
    return this;
  }

  @override
  Future<List<CalendarEntry>> events({
    required DateTime from,
    required DateTime to,
  }) async {
    logins.add(_login);
    if (fails) throw const CalendarFailure('http 500');
    return [...entries];
  }

  @override
  Future<List<CalendarTask>> tasks() async => [...taskList];

  @override
  Future<void> addTask({
    required String title,
    required String notes,
    required TaskDue? due,
    required Duration? reminder,
    String? link,
  }) async => taskList.add(
    CalendarTask(
      id: title,
      title: title,
      notes: notes,
      due: due,
      done: false,
      link: link,
    ),
  );

  @override
  Future<void> updateTask(
    String id, {
    String? title,
    String? notes,
    ({TaskDue? value})? due,
    ({Duration? offset})? reminder,
    bool? done,
  }) => throw UnimplementedError();

  @override
  Future<void> add({
    required String title,
    required DateTime start,
    required DateTime end,
    required bool allDay,
    required String notes,
    required Duration? reminder,
    List<String> guests = const [],
  }) => throw UnimplementedError();

  @override
  Future<void> update(
    String seriesId, {
    String? title,
    String? notes,
    ({DateTime start, DateTime end, bool allDay})? times,
    ({Duration? offset})? reminder,
    ({List<String> added, List<String> removed})? guests,
  }) => throw UnimplementedError();

  @override
  Future<void> delete(String seriesId) => throw UnimplementedError();

  @override
  Future<void> answer(String seriesId, String status) =>
      throw UnimplementedError();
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
