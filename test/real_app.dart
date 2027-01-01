import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart'
    show ReminderKeeper, TaskDraft;
import 'package:superapp/main.dart';
import 'package:superapp/one_sign_in.dart';

import 'fake_calendar.dart';
import 'fake_docs.dart';

final login =
    'Basic ${base64Encode(utf8.encode('+12125550123@numberinbox.test:app-password'))}';

class FakeChat implements ChatAccount {
  @override
  String? userId;
  bool fails = false;
  Completer<void>? hold;
  late void Function() endSession;

  @override
  void onSignedOut(void Function() listener) => endSession = () {
    userId = null;
    listener();
  };

  @override
  Future<void> signIn(String mailLogin) async {
    await hold?.future;
    if (fails) throw StateError('offline');
    userId = '@${phoneNumberOf(mailLogin)}:numberinbox.test';
  }

  @override
  Future<void> signOut() async => userId = null;
}

/// Stands for a feature: an app with its own navigator and inherited scope.
Widget feature(String name) => MaterialApp(
  home: Builder(
    builder: (context) => TextButton(
      onPressed: () => Navigator.of(
        context,
        rootNavigator: true,
      ).push(MaterialPageRoute<void>(builder: (_) => Text('$name details'))),
      child: Text('$name home'),
    ),
  ),
);

late ValueNotifier<String?> mail;
late FakeChat chat;
late FakeCalendar calendar;
late FakeDocs docs;

/// A tab of the bar, which shows icons only.
Finder tabOf(String name) => find.byKey(Key('tab_$name'));

Color? tabColor(WidgetTester tester, String name) => tester
    .widget<Icon>(find.descendant(of: tabOf(name), matching: find.byType(Icon)))
    .color;

/// The app as `main` shows it, with its own theme and navigation, on a phone set
/// to a 24-hour clock and the largest text.
Future<void> pump(
  WidgetTester tester, {
  Future<Widget> Function()? startMail,
  Future<Widget> Function()? startChat,
  ValueNotifier<int?>? openTab,
  ValueNotifier<String?>? openEvent,
  ReminderKeeper? reminders,
  ValueNotifier<TaskDraft?>? newTask,
  Future<bool> Function(String link)? openEmail,
  Future<bool> Function(String link)? openMessage,
}) async {
  tester.platformDispatcher
    ..alwaysUse24HourFormatTestValue = true
    ..textScaleFactorTestValue = 3.1;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  mail = ValueNotifier(null);
  chat = FakeChat();
  calendar = FakeCalendar();
  docs = FakeDocs();
  await tester.pumpWidget(
    SuperApp(
      oneSignIn: OneSignIn(mailLogin: mail, chat: Future.value(chat)),
      startMail: startMail ?? () async => feature('mail'),
      startChat: startChat ?? () async => feature('chat'),
      calendar: calendar.call,
      docs: docs.call,
      openTab: openTab,
      openEvent: openEvent,
      reminders: reminders,
      newTask: newTask,
      openEmail: openEmail,
      openMessage: openMessage,
    ),
  );
  await tester.pumpAndSettle();
}
