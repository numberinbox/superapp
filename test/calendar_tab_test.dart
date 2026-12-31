import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart'
    show CalendarFailure;
import 'package:superapp/calendar_tab.dart';
import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';

import 'fake_calendar.dart';

/// The mail server's connection, as mail's client offers it.
class FakeMail implements CalendarClient {
  final sent = <(String, String)>[];
  final responses = <(String, String, String)>[];
  bool fails = false;

  @override
  Future<String> address(String authorization) async {
    if (fails) throw const CalendarException('http 401');
    return 'me@numberinbox.test';
  }

  @override
  Future<List<Map<String, dynamic>>> send(
    String authorization,
    List<(String, Map<String, Object?>)> calls, {
    List<String> using = const [],
  }) async {
    if (fails) throw const CalendarException('forbidden');
    sent.addAll([for (final (method, _) in calls) (authorization, method)]);
    return [for (final _ in calls) <String, dynamic>{}];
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

void main() {
  final start = DateTime.now().toUtc().add(const Duration(days: 1));
  final end = start.add(const Duration(minutes: 5));

  testWidgets('the next login sees nothing of the last one', (tester) async {
    final server = FakeCalendar();
    final login = ValueNotifier<String?>('Basic first');
    server.entries.add(entry('Lunch', start, end, location: 'Cafe'));
    await tester.pumpWidget(
      CalendarTab(store: server.call, login: login, visible: true),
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

  test("the calendar's requests go out under the login", () async {
    final mail = FakeMail();
    final store = mailCalendarStore(mail, 'Basic first');
    await store.delete('e');
    await store.answer('e', 'declined');
    expect(mail.sent, [('Basic first', 'CalendarEvent/set')]);
    expect(mail.responses, [('Basic first', 'e', 'declined')]);
  });

  test('a server failure is one the calendar app can show', () async {
    final store = mailCalendarStore(FakeMail()..fails = true, 'Basic first');
    for (final request in [
      () => store.events(from: start, to: end),
      () => store.delete('e'),
      () => store.answer('e', 'declined'),
    ]) {
      await expectLater(request(), throwsA(isA<CalendarFailure>()));
    }
  });
}
