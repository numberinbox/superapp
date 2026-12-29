import 'package:flutter/material.dart';
import 'package:kalender/kalender.dart';
import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';

/// A server event as the calendar views draw it.
class AppEvent extends KalenderEvent {
  AppEvent(this.entry)
    : super(
        id: entry.id,
        start: entry.allDay ? _date(entry.start) : entry.start,
        end: entry.allDay ? _date(entry.end) : entry.end,
        isAllDay: entry.allDay,
      );

  final CalendarEntry entry;

  String get title => entry.title.isEmpty ? '(No title)' : entry.title;

  /// The same calendar date here as on the server, whatever the time zone.
  static DateTime _date(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  @override
  AppEvent copyWithData({required DateTime start, required DateTime end}) =>
      AppEvent(entry);

  @override
  bool operator ==(Object other) =>
      other is AppEvent &&
      super == other &&
      other.entry.title == entry.title &&
      other.entry.notes == entry.notes &&
      other.entry.location == entry.location;

  @override
  int get hashCode =>
      Object.hash(super.hashCode, entry.title, entry.notes, entry.location);
}

/// `Tue, Jan 5, 10:00 – 11:00`, or the days of an all-day event.
String describeTime(BuildContext context, CalendarEntry entry) {
  final words = MaterialLocalizations.of(context);
  String day(DateTime date) => words.formatMediumDate(date);
  String time(DateTime date) => words.formatTimeOfDay(
    TimeOfDay.fromDateTime(date),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  if (entry.allDay) {
    // The end is the day after the last one.
    final last = DateTime(entry.end.year, entry.end.month, entry.end.day - 1);
    final first = DateTime(
      entry.start.year,
      entry.start.month,
      entry.start.day,
    );
    return last.isAfter(first) ? '${day(first)} – ${day(last)}' : day(first);
  }
  final start = entry.start.toLocal();
  final end = entry.end.toLocal();
  final until = DateUtils.isSameDay(start, end)
      ? time(end)
      : '${day(end)}, ${time(end)}';
  return '${day(start)}, ${time(start)} – $until';
}
