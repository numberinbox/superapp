import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/features/calendar/calendar_event.dart';
import 'package:superapp/features/calendar/calendar_tab.dart';

import 'fake_calendar.dart';

void main() {
  final today = DateTime(2027, 1, 5, 8, 30);
  late FakeCalendar server;
  late ValueNotifier<String?> login;

  setUp(() {
    server = FakeCalendar();
    login = ValueNotifier('Basic first');
  });

  Future<void> pump(WidgetTester tester, {bool visible = true}) async {
    await tester.pumpWidget(
      CalendarTab(
        client: server,
        login: login,
        visible: visible,
        now: () => today,
      ),
    );
    await tester.pumpAndSettle();
  }

  void lunch() => server.entries.add(
    entry(
      'Lunch',
      DateTime(2027, 1, 5, 12).toUtc(),
      DateTime(2027, 1, 5, 13).toUtc(),
      notes: 'bring cash',
      location: 'Cafe',
    ),
  );

  test('an all-day event keeps its dates in every time zone', () {
    final event = AppEvent(
      entry(
        'Holiday',
        DateTime.utc(2027, 1, 6),
        DateTime.utc(2027, 1, 8),
        allDay: true,
      ),
    );
    expect(event.isAllDay, true);
    expect(event.start.toLocal(), DateTime(2027, 1, 6));
    expect(event.end.toLocal(), DateTime(2027, 1, 8));
  });

  testWidgets('nothing is asked for until the tab is shown', (tester) async {
    await pump(tester, visible: false);
    expect(server.logins, isEmpty);
    await pump(tester);
    expect(server.logins, ['Basic first']);
  });

  testWidgets('each return to the tab loads again', (tester) async {
    await pump(tester);
    await pump(tester, visible: false);
    lunch();
    await pump(tester);
    expect(server.logins, hasLength(2));
    expect(find.text('Lunch'), findsOneWidget);
  });

  testWidgets('an upcoming event opens its details', (tester) async {
    lunch();
    await pump(tester);
    expect(find.text('No upcoming events'), findsNothing);
    await tester.tap(find.text('Lunch'));
    await tester.pumpAndSettle();
    expect(find.text('Cafe'), findsOneWidget);
    expect(find.text('bring cash'), findsOneWidget);
    expect(find.textContaining('12:00 PM – 1:00 PM'), findsOneWidget);
  });

  testWidgets('an empty calendar says so', (tester) async {
    await pump(tester);
    expect(find.text('No upcoming events'), findsOneWidget);
  });

  testWidgets('a failure can be retried', (tester) async {
    server.fails = true;
    await pump(tester);
    expect(find.text("Couldn't load your calendar."), findsOneWidget);
    server.fails = false;
    lunch();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text("Couldn't load your calendar."), findsNothing);
  });

  testWidgets('the month shows events and loads the months it moves to', (
    tester,
  ) async {
    lunch();
    await pump(tester);
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('January 2027'), findsOneWidget);
    expect(find.text('Wed'), findsOneWidget);
    expect(find.text('Lunch'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('February 2027'), findsOneWidget);
    final (from, to) = server.ranges.last;
    expect(from.isBefore(DateTime.utc(2027, 2, 1)), true);
    expect(to.isAfter(DateTime.utc(2027, 2, 28)), true);
  });

  testWidgets('a new event needs a title, then shows in the list', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byTooltip('New event'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Add a title.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Review');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Review'), findsOneWidget);
    expect(server.entries.single.start, DateTime(2027, 1, 5, 9));
    expect(server.entries.single.end, DateTime(2027, 1, 5, 10));
  });

  testWidgets('an all-day event ends the day after its last', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('New event'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Off');
    await tester.tap(find.text('All day'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(server.entries.single.allDay, true);
    expect(server.entries.single.start, DateTime(2027, 1, 5));
    expect(server.entries.single.end, DateTime(2027, 1, 6));
  });

  testWidgets('a refused save stays on the form', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('New event'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Review');
    server.fails = true;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't save the event. Try again."), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
  });

  testWidgets('the next login sees nothing of the last one', (tester) async {
    lunch();
    await pump(tester);
    await tester.tap(find.text('Lunch'));
    await tester.pumpAndSettle();
    login.value = null;
    await tester.pumpAndSettle();
    expect(find.text('Cafe'), findsNothing);
    server.entries.clear();
    login.value = 'Basic second';
    await tester.pumpAndSettle();
    expect(find.text('Lunch'), findsNothing);
    expect(find.text('Cafe'), findsNothing);
    expect(server.logins.last, 'Basic second');
  });
}
