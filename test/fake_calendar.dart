import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';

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
  }) async {
    if (fails) throw const CalendarException('overQuota');
    entries.add(entry(title, start, end, allDay: allDay, notes: notes));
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
}) => CalendarEntry(
  id: title,
  title: title,
  notes: notes,
  location: location,
  start: start,
  end: end,
  allDay: allDay,
  repeats: false,
);
