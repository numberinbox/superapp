// Adds and ticks a task, then adds an event on a device and opens it from the
// reminder that rings.
// Run by dev/superapp.sh in numberinbox/mobile-ci.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'steps.dart';

String two(int number) => '$number'.padLeft(2, '0');

/// Types into the date or time dialog that [button] opens.
Future<void> choose(
  PatrolIntegrationTester $,
  Finder button,
  String typing,
  List<String> values, {
  String? half,
}) async {
  await $(button).tap();
  await $(find.byTooltip(typing)).tap();
  final fields = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  for (final (index, value) in values.indexed) {
    await $(fields.at(index)).enterText(value);
  }
  if (half != null) await $(half).tap();
  await $('OK').tap();
}

/// The switch between Calendar and Tasks, apart from the one between apps.
Finder section(String name) => find.descendant(
  of: find.byWidgetPredicate((widget) => widget is SegmentedButton),
  matching: find.text(name),
);

/// A task added on the phone and ticked is kept as done by the server.
Future<void> addAndTickTask(PatrolIntegrationTester $) async {
  final task = 'task ${DateTime.now().microsecondsSinceEpoch}';
  await $(section('Tasks')).waitUntilVisible(timeout: slow);
  await $(section('Tasks')).tap();
  await $(find.byTooltip('New task')).tap();
  await $(find.widgetWithText(TextField, 'Title')).enterText(task);
  await $('Save').tap(settlePolicy: SettlePolicy.trySettle);
  await $(task).waitUntilVisible(timeout: slow);

  await $(
    find.descendant(
      of: find.widgetWithText(ListTile, task),
      matching: find.byType(Checkbox),
    ),
  ).tap(settlePolicy: SettlePolicy.trySettle);

  // Away and back, so the list is the server's.
  await $(section('Calendar')).tap(settlePolicy: SettlePolicy.trySettle);
  await $(section('Tasks')).tap();
  await $(find.textContaining('Done (')).waitUntilVisible(timeout: slow);
  await $(find.textContaining('Done ('))
      .tap(settlePolicy: SettlePolicy.trySettle);
  await $(task).scrollTo();
  expect(
    $.tester
        .widget<Checkbox>(
          find.descendant(
            of: find.widgetWithText(ListTile, task),
            matching: find.byType(Checkbox),
          ),
        )
        .value,
    isTrue,
  );
  await $(section('Calendar')).tap(settlePolicy: SettlePolicy.trySettle);
}

void main() {
  // The phone is asked to wait for the reminder, longer than Patrol allows.
  final patient = PlatformAutomatorConfig.fromOptions(
    connectionTimeout: const Duration(minutes: 4),
  );
  patrolTest(
    'a reminder rings and opens its event',
    platformAutomatorConfig: patient,
    ($) async {
      await startSignedIn($);
      await openTab($, 'Calendar');
      await addAndTickTask($);

      final title = 'reminder ${DateTime.now().microsecondsSinceEpoch}';
      await $(find.byTooltip('New event')).waitUntilVisible(timeout: slow);
      await $(find.byTooltip('New event')).tap();
      await $(find.widgetWithText(TextField, 'Title')).enterText(title);

      await $(find.byType(DropdownButton<Duration?>)).tap();
      await $(find.text('At the start').last).tap();

      // The first row of buttons is the start: its date, then its time.
      final start = DateTime.now().add(const Duration(minutes: 2));
      final buttons = find.descendant(
        of: find.widgetWithText(Wrap, 'Start'),
        matching: find.byType(TextButton),
      );
      await choose($, buttons.at(0), 'Switch to input', [
        '${two(start.month)}/${two(start.day)}/${start.year}',
      ]);
      await choose($, buttons.at(1), 'Switch to text input mode', [
        '${start.hour % 12 == 0 ? 12 : start.hour % 12}',
        two(start.minute),
      ], half: start.hour < 12 ? 'AM' : 'PM');
      await $('Save').tap(settlePolicy: SettlePolicy.trySettle);
      await $(title).waitUntilVisible(timeout: slow);

      // From here the phone does it, with the app in the background.
      final phone = $.platformAutomator.mobile;
      await phone.pressHome();
      await phone.openNotifications();
      await phone.tapOnNotificationBySelector(
        Selector(textContains: title),
        timeout: const Duration(minutes: 3),
      );

      await $(find.byTooltip('Edit')).waitUntilVisible(timeout: slow);
      expect($(title), findsWidgets);
    },
  );
}
