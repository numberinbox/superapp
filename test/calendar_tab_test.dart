import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart'
    show CalendarFailure;
import 'package:superapp/calendar_tab.dart';

import 'fake_calendar.dart';

void main() {
  final start = DateTime.now().toUtc().add(const Duration(days: 1));
  final end = start.add(const Duration(minutes: 5));

  testWidgets('the next login sees nothing of the last one', (tester) async {
    final server = FakeCalendar();
    final login = ValueNotifier<String?>('Basic first');
    server.entries.add(entry('Lunch', start, end, location: 'Cafe'));
    await tester.pumpWidget(
      CalendarTab(client: server, login: login, visible: true),
    );
    await tester.pumpAndSettle();
    expect(server.logins, ['Basic first']);
    await tester.tap(find.text('Lunch'));
    await tester.pumpAndSettle();
    expect(find.text('Cafe'), findsOneWidget);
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

  test('events reach the server and come back whole', () async {
    final server = FakeCalendar();
    final store = MailCalendarStore(server, 'Basic first');
    await store.add(
      title: 'Off',
      start: start,
      end: end,
      allDay: true,
      notes: 'rest',
      reminder: const Duration(hours: 9),
    );
    final kept = (await store.events(from: start, to: end)).single;
    expect(
      (kept.title, kept.start, kept.end, kept.allDay, kept.notes),
      ('Off', start, end, true, 'rest'),
    );
    expect(server.ranges.single, (start, end));
    expect(kept.reminder, const Duration(hours: 9));
  });

  test('a server failure is one the calendar app can show', () async {
    final server = FakeCalendar()..fails = true;
    final store = MailCalendarStore(server, 'Basic first');
    await expectLater(
      store.events(from: start, to: end),
      throwsA(isA<CalendarFailure>()),
    );
  });

  test('changes reach the server under the same login', () async {
    final server = FakeCalendar();
    final store = MailCalendarStore(server, 'Basic first');
    final times = (start: start, end: end, allDay: false);
    await store.update('base', title: 'Dinner', notes: '', times: times);
    await store.update('base', reminder: (offset: null));
    await store.delete('base');
    await store.answer('base', 'declined');
    expect(server.updates, [
      ('Basic first', 'base', 'Dinner', '', times),
      ('Basic first', 'base', null, null, null),
    ]);
    expect(server.reminders, [('base', null)]);
    expect(server.deleted, [('Basic first', 'base')]);
    expect(server.responses, [('Basic first', 'base', 'declined')]);
  });

  test('what can be done with an event comes through', () async {
    final server = FakeCalendar();
    server.entries.add(
      entry(
        'Sync',
        start,
        end,
        seriesId: 'base',
        mine: true,
        answer: 'tentative',
        hasGuests: true,
        cancelled: true,
      ),
    );
    final kept = (await MailCalendarStore(
      server,
      'Basic first',
    ).events(from: start, to: end)).single;
    expect(
      (kept.seriesId, kept.mine, kept.answer, kept.hasGuests, kept.cancelled),
      ('base', true, 'tentative', true, true),
    );
  });

  test('a refused change is one the calendar app can show', () async {
    final server = FakeCalendar()..fails = true;
    final store = MailCalendarStore(server, 'Basic first');
    for (final change in [
      () => store.update('e', title: 'x'),
      () => store.delete('e'),
      () => store.answer('e', 'declined'),
    ]) {
      await expectLater(change(), throwsA(isA<CalendarFailure>()));
    }
  });
}
