import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart'
    show CalendarTask, TaskDraft;

import 'real_app.dart';

const email = 'numberinbox:email/abc';
const message = 'matrix:roomid/room:numberinbox.com/e/event';

void main() {
  for (final (from, tab, link) in [
    ('an email', 'Mail', email),
    ('a chat message', 'Chat', message),
  ]) {
    testWidgets('a task made from $from, then back there', (tester) async {
      final newTask = ValueNotifier<TaskDraft?>(null);
      await pump(tester, newTask: newTask);
      mail.value = login;
      await tester.pumpAndSettle();
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();

      newTask.value = (title: 'Bring cake', link: link);
      await tester.pumpAndSettle();
      expect(find.text('New task').hitTestable(), findsOneWidget);
      expect(find.text('Bring cake').hitTestable(), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(calendar.taskList.single.link, link);
      expect(
        find.text('${tab.toLowerCase()} home').hitTestable(),
        findsOneWidget,
      );
    });
  }

  Future<void> openTask(WidgetTester tester, String link, String label) async {
    calendar.taskList.add(
      CalendarTask(
        id: 'a',
        title: 'Reply',
        notes: '',
        due: null,
        done: false,
        link: link,
      ),
    );
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets("a task's email link opens Mail on it", (tester) async {
    final opened = <String>[];
    await pump(
      tester,
      openEmail: (link) async {
        opened.add(link);
        return true;
      },
    );

    await openTask(tester, email, 'Open email');

    expect(opened, [email]);
    expect(find.text('mail home').hitTestable(), findsOneWidget);
  });

  testWidgets("a task's message link opens Chat on it", (tester) async {
    final opened = <String>[];
    await pump(
      tester,
      openMessage: (link) async {
        opened.add(link);
        return true;
      },
    );

    await openTask(tester, message, 'Open chat message');

    expect(opened, [message]);
    expect(find.text('chat home').hitTestable(), findsOneWidget);
  });

  testWidgets('a link to something gone stays on the task', (tester) async {
    await pump(tester, openEmail: (_) async => false);

    await openTask(tester, email, 'Open email');
    await tester.ensureVisible(find.text('This email is no longer there.'));
    await tester.pumpAndSettle();

    expect(
      find.text('This email is no longer there.').hitTestable(),
      findsOneWidget,
    );
  });
}
