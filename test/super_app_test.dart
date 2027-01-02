import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twake_chat/embedding/host_call.dart';
import 'package:twake_chat/utils/android_call_screen.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart'
    show CalendarEntry, ReminderKeeper;
import 'package:numberinbox_docs/numberinbox_docs.dart' show DocFile, Person;
import 'package:superapp/main.dart';
import 'package:superapp/mode_bar.dart';
import 'package:superapp/one_sign_in.dart';
import 'package:superapp/people_names.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:model/numberinbox/person_name.dart' as mail_names;
import 'package:twake_chat/embedding/person_name.dart' as chat_names;
import 'package:tmail_ui_user/main/utils/ios_notification_manager.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';
import 'package:twake_chat/embedding/host_theme.dart';

import 'fake_calendar.dart';
import 'fake_docs.dart';
import 'real_app.dart';

void main() {
  const alex = Person(name: 'Alex', number: '212 555 0134');
  const number = '+12125550134';

  PeopleNames namesOf(List<Person> Function() contacts) {
    SharedPreferences.setMockInitialValues({});
    final names = PeopleNames(saved: () async => contacts());
    addTearDown(() {
      mail_names.hostPersonName = null;
      mail_names.hostCountryChosen = null;
      chat_names.hostPersonName = null;
      chat_names.hostCountryChosen = null;
      names.dispose();
    });
    return names;
  }

  testWidgets('a country chosen in one app gives the name in every app', (
    tester,
  ) async {
    final names = namesOf(() => const [alex]);
    giveNames(names);
    await tester.pump();
    expect(mail_names.hostPersonName?.call(number), isNull);

    chat_names.hostCountryChosen?.call('212 555 0134', number);
    await tester.pump();

    expect(mail_names.hostPersonName?.call(number), 'Alex');
    expect(chat_names.hostPersonName?.call(number), 'Alex');
    expect(await names.names(), {number: 'Alex'});
  });

  testWidgets('names that arrive later show without a restart', (tester) async {
    var contacts = const <Person>[];
    final names = namesOf(() => contacts);
    giveNames(names);
    mail = ValueNotifier('Basic me');
    chat = FakeChat();
    await tester.pumpWidget(
      SuperApp(
        oneSignIn: OneSignIn(mailLogin: mail, chat: Future.value(chat)),
        startMail: () async => MaterialApp(
          home: Builder(
            builder: (_) =>
                Text(mail_names.hostPersonName?.call(number) ?? 'no name'),
          ),
        ),
        startChat: () async => feature('chat'),
        calendar: FakeCalendar().call,
        docs: FakeDocs().call,
        names: names,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('no name'), findsOneWidget);

    contacts = const [Person(name: 'Dana', number: '+1 212 555 0134')];
    await names.load();
    await tester.pumpAndSettle();

    expect(find.text('Dana'), findsOneWidget);
  });

  testWidgets('a call that rings while mail is open brings up chat', (
    tester,
  ) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);

    hostCallRinging.value = true;
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
    hostCallRinging.value = false;
  });

  testWidgets('mail cannot be reached over the lock screen', (tester) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();

    AndroidCallScreen.isOverLock.value = true;
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
    expect(find.byType(ModeBar), findsNothing);

    // Back stays on the call: no way to mail, and the app is not closed.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
    expect(find.text('mail home').hitTestable(), findsNothing);

    AndroidCallScreen.isOverLock.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(ModeBar), findsOneWidget);
  });

  // A ringing call opens the app behind the lock screen, where Android stops
  // drawing at once. Chat must still be built, or its call screen never shows.
  testWidgets('chat that arrives after drawing stopped is still built', (
    tester,
  ) async {
    final chatApp = Completer<Widget>();
    mail = ValueNotifier(null);
    chat = FakeChat();
    await tester.pumpWidget(
      SuperApp(
        oneSignIn: OneSignIn(mailLogin: mail, chat: Future.value(chat)),
        startMail: () async => feature('mail'),
        startChat: () => chatApp.future,
        calendar: FakeCalendar().call,
        docs: FakeDocs().call,
      ),
    );
    await tester.pump();
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }

    // The frame asked for before it stopped.
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);

    // Like chat's own first screen, which loads its translations between
    // frames.
    chatApp.complete(
      FutureBuilder<void>(
        future: Future.delayed(const Duration(milliseconds: 300)),
        builder: (_, loaded) => loaded.connectionState == ConnectionState.done
            ? feature('chat')
            : const SizedBox(),
      ),
    );
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('chat home', skipOffstage: false), findsOneWidget);
  });

  testWidgets('a tapped notification leaves Calendar for its tab', (
    tester,
  ) async {
    final openTab = ValueNotifier<int?>(null);
    await pump(tester, openTab: openTab);
    mail.value = login;
    await tester.pumpAndSettle();

    for (final (tab, home) in [(0, 'mail home'), (1, 'chat home')]) {
      await tester.tap(tabOf('Calendar'));
      await tester.pumpAndSettle();
      expect(find.text('Upcoming').hitTestable(), findsOneWidget);

      openTab.value = tab;
      await tester.pumpAndSettle();
      expect(find.text(home).hitTestable(), findsOneWidget);
    }
  });

  test('a tapped notification of either app asks for its tab', () {
    final openTab = ValueNotifier<int?>(null);
    followTaps(openTab);
    addTearDown(() => hostMailOpened = hostChatOpened = null);

    hostMailOpened!();
    expect(openTab.value, 0);
    hostChatOpened!();
    expect(openTab.value, 1);
  });

  testWidgets('a tapped notification opens its tab', (tester) async {
    final openTab = ValueNotifier<int?>(null);
    await pump(tester, openTab: openTab);
    mail.value = login;
    await tester.pumpAndSettle();

    openTab.value = 1;
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);

    // Again after the person moved away: the same tab is a new request.
    await tester.tap(tabOf('Mail'));
    await tester.pumpAndSettle();
    openTab.value = 1;
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);

    openTab.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);
  });

  testWidgets('a notification that opened the app shows its tab', (
    tester,
  ) async {
    await pump(tester, openTab: ValueNotifier(1));
    mail.value = login;
    await tester.pumpAndSettle();

    expect(find.text('chat home').hitTestable(), findsOneWidget);
  });

  /// An event two hours from now that reminds ten minutes before.
  CalendarEntry soon() {
    final start = DateTime.now().toUtc().add(const Duration(hours: 2));
    return entry(
      'Lunch',
      start,
      start.add(const Duration(hours: 1)),
      location: 'Cafe',
      reminder: const Duration(minutes: -10),
    );
  }

  testWidgets('reminders follow the sign-in, without opening Calendar', (
    tester,
  ) async {
    final device = FakeReminders();
    await pump(tester, reminders: ReminderKeeper(device));
    calendar.entries.add(soon());
    mail.value = login;
    await tester.pumpAndSettle();
    expect(device.scheduled.values.map((r) => r.title), ['Lunch']);

    mail.value = null;
    await tester.pumpAndSettle();
    expect(device.scheduled, isEmpty);
  });

  testWidgets('leaving and coming back schedules them again', (tester) async {
    final device = FakeReminders();
    await pump(tester, reminders: ReminderKeeper(device));
    mail.value = login;
    await tester.pumpAndSettle();
    expect(device.scheduled, isEmpty);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      // Answered in Mail, or made elsewhere, since the last look.
      calendar.entries.add(soon());
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(device.scheduled, hasLength(1));

    device.scheduled.clear();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(device.scheduled, hasLength(1));
  });

  testWidgets('a tapped reminder opens its event in Calendar', (tester) async {
    final openEvent = ValueNotifier<String?>(null);
    await pump(tester, openEvent: openEvent);
    calendar.entries.add(soon());
    mail.value = login;
    await tester.pumpAndSettle();

    openEvent.value = 'Lunch';
    await tester.pumpAndSettle();
    expect(find.text('Cafe').hitTestable(), findsOneWidget);
  });

  testWidgets('Calendar follows the phone\'s clock and text size', (
    tester,
  ) async {
    await pump(tester);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day + 1, 14);
    calendar.entries.add(
      entry('Lunch', start, start.add(const Duration(hours: 1))),
    );
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Calendar'));
    await tester.pumpAndSettle();

    final time = find.textContaining('14:00 – 15:00');
    expect(time, findsOneWidget);
    expect(MediaQuery.textScalerOf(tester.element(time)).scale(10), 31);
  });

  testWidgets('signed out there is only mail, with no tabs', (tester) async {
    await pump(tester);
    expect(find.text('mail home'), findsOneWidget);
    expect(find.byType(ModeBar), findsNothing);
  });

  testWidgets('one sign-in opens both, and sign-out closes both', (
    tester,
  ) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);

    mail.value = null;
    await tester.pumpAndSettle();
    expect(find.byType(ModeBar), findsNothing);
    expect(find.text('mail home').hitTestable(), findsOneWidget);
    expect(chat.userId, isNull);
  });

  testWidgets('a failure hides the chat sign-in until a retry works', (
    tester,
  ) async {
    await pump(tester);
    chat.fails = true;
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsNothing);
    expect(find.semantics.byLabel('chat home'), findsNothing);

    chat.fails = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
  });

  testWidgets('chat signed out by itself never shows its sign-in', (
    tester,
  ) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();

    chat.fails = true;
    chat.endSession();
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('a feature is its own root navigator', (tester) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('chat home'));
    await tester.pumpAndSettle();
    expect(find.text('chat details'), findsOneWidget);
    expect(find.byType(ModeBar).hitTestable(), findsOneWidget);
  });

  testWidgets('back in Chat closes the chat page and not a mail page', (
    tester,
  ) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(find.text('mail home'));
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('chat home'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
    await tester.tap(tabOf('Mail'));
    await tester.pumpAndSettle();
    expect(find.text('mail details').hitTestable(), findsOneWidget);
  });

  testWidgets('back on the first chat page goes to mail, then leaves', (
    tester,
  ) async {
    var left = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') left++;
        return null;
      },
    );
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);
    expect(left, 0);
    await tester.binding.handlePopRoute();
    expect(left, 1);
  });

  testWidgets('mail that cannot start leaves chat usable', (tester) async {
    await pump(tester, startMail: () async => throw StateError('mail broke'));
    expect(find.textContaining('Mail failed to start'), findsOneWidget);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
  });

  testWidgets('chat that cannot start leaves mail usable', (tester) async {
    await pump(tester, startChat: () async => throw StateError('chat broke'));
    mail.value = login;
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chat failed to start'), findsOneWidget);
  });

  testWidgets('a spinner shows only while chat is connecting', (tester) async {
    await pump(tester);
    // Off stage too: a hidden animation would keep the phone awake.
    final spinner = find.byType(CircularProgressIndicator, skipOffstage: false);
    expect(spinner, findsNothing);
    chat.hold = Completer();
    mail.value = login;
    await tester.pump();
    expect(spinner, findsOneWidget);
    chat.hold!.complete();
    await tester.pumpAndSettle();
    expect(spinner, findsNothing);
  });

  testWidgets('each tab keeps its page while the other is used', (
    tester,
  ) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(find.text('mail home'));
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('chat home'));
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Mail'));
    await tester.pumpAndSettle();
    expect(find.text('mail details').hitTestable(), findsOneWidget);
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('chat details').hitTestable(), findsOneWidget);
  });

  testWidgets('back in Calendar closes its page, then goes to Mail', (
    tester,
  ) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    expect(calendar.logins, isEmpty);
    await tester.tap(tabOf('Calendar'));
    await tester.pumpAndSettle();
    expect(calendar.logins, [login]);
    await tester.tap(find.byTooltip('New event'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsNothing);
    expect(find.byTooltip('New event').hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);
  });

  testWidgets('back in Docs leaves the folder, then goes to Mail', (
    tester,
  ) async {
    await pump(tester);
    docs.folders
      ..[''] = [
        const DocFile(id: 't', accountId: 'b', name: 'Trips', isFolder: true),
      ]
      ..['Trips'] = [const DocFile(id: 'p', accountId: 'b', name: 'Plan.docx')];
    mail.value = login;
    await tester.pumpAndSettle();
    expect(docs.logins, isEmpty);
    await tester.tap(tabOf('Docs'));
    await tester.pumpAndSettle();
    expect(docs.logins, [login]);
    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(find.text('Plan.docx').hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Plan.docx'), findsNothing);
    expect(find.text('Trips').hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);
  });

  testWidgets('a calendar that cannot load leaves mail and chat usable', (
    tester,
  ) async {
    await pump(tester);
    calendar.fails = true;
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your calendar."), findsOneWidget);
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
    await tester.tap(tabOf('Mail'));
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);
  });

  testWidgets('the next sign-in starts in Mail', (tester) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(tabOf('Chat'));
    await tester.pumpAndSettle();
    mail.value = null;
    await tester.pumpAndSettle();
    mail.value = login;
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);
  });

  group('the bar looks like part of the visible app', () {
    // Mail is white with a teal accent; it has no dark mode.
    const white = Color(0xFFFFFFFF);
    const teal = Color(0xFF0B7A94);
    ThemeData chatTheme(Brightness brightness, Color page) =>
        ThemeData(brightness: brightness, scaffoldBackgroundColor: page);
    final chatLight = chatTheme(Brightness.light, const Color(0xFFFEFEFE));
    final chatDark = chatTheme(Brightness.dark, const Color(0xFF121212));

    setUp(() => hostTheme.value = null);
    tearDown(() => hostTheme.value = null);

    ThemeData barTheme(WidgetTester tester) =>
        tester.widget<ModeBar>(find.byType(ModeBar)).theme;

    Future<void> open(WidgetTester tester, String tab) async {
      await tester.tap(tabOf(tab));
      await tester.pumpAndSettle();
    }

    testWidgets('Mail colours on Mail, chat colours on Chat', (tester) async {
      await pump(tester);
      hostTheme.value = chatDark;
      mail.value = login;
      await tester.pumpAndSettle();
      expect(barTheme(tester).scaffoldBackgroundColor, white);
      expect(barTheme(tester).colorScheme.primary, teal);

      await open(tester, 'Chat');
      expect(barTheme(tester), chatDark);

      await open(tester, 'Mail');
      expect(barTheme(tester).scaffoldBackgroundColor, white);
    });

    testWidgets('Calendar is light like Mail while chat is dark', (
      tester,
    ) async {
      await pump(tester);
      hostTheme.value = chatDark;
      mail.value = login;
      await tester.pumpAndSettle();
      await open(tester, 'Chat');
      expect(barTheme(tester), chatDark);

      await open(tester, 'Calendar');
      expect(barTheme(tester).scaffoldBackgroundColor, white);
      expect(
        Theme.of(tester.element(find.text('Upcoming'))).brightness,
        Brightness.light,
      );

      await open(tester, 'Chat');
      expect(barTheme(tester), chatDark);
    });

    testWidgets('Docs is light like Mail while chat is dark', (tester) async {
      await pump(tester);
      hostTheme.value = chatDark;
      mail.value = login;
      await tester.pumpAndSettle();
      await open(tester, 'Docs');
      expect(barTheme(tester).scaffoldBackgroundColor, white);
      expect(
        Theme.of(tester.element(find.text('No documents yet'))).brightness,
        Brightness.light,
      );
    });

    testWidgets('it follows chat changing to dark at once', (tester) async {
      await pump(tester);
      mail.value = login;
      await tester.pumpAndSettle();
      await open(tester, 'Chat');
      hostTheme.value = chatLight;
      await tester.pump();
      expect(barTheme(tester), chatLight);
      hostTheme.value = chatDark;
      await tester.pump();
      expect(barTheme(tester), chatDark);
    });

    testWidgets('Chat is magenta before it has a theme', (tester) async {
      await pump(tester);
      mail.value = login;
      await tester.pumpAndSettle();
      await open(tester, 'Chat');
      expect(barTheme(tester).scaffoldBackgroundColor, white);
      expect(tabColor(tester, 'Chat'), const Color(0xFF932878));
      await open(tester, 'Mail');
      expect(tabColor(tester, 'Mail'), teal);
    });

    testWidgets('the cover over chat has the same page colour', (tester) async {
      Color cover() => tester
          .widget<ColoredBox>(
            find
                .descendant(
                  of: find.byType(ChatConnecting),
                  matching: find.byType(ColoredBox),
                )
                .first,
          )
          .color;

      await pump(tester);
      chat.fails = true;
      mail.value = login;
      await tester.pumpAndSettle();
      await open(tester, 'Chat');
      expect(cover(), white);
      hostTheme.value = chatDark;
      await tester.pump();
      expect(cover(), chatDark.scaffoldBackgroundColor);
    });

    testWidgets('the status bar is readable over the dark cover', (
      tester,
    ) async {
      await pump(tester);
      chat.fails = true;
      hostTheme.value = chatDark;
      mail.value = login;
      await tester.pumpAndSettle();
      // The cover is under the status bar.
      tester.view.padding = const FakeViewPadding(top: 72);
      addTearDown(tester.view.reset);
      await open(tester, 'Chat');

      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.light,
      );
    });

    testWidgets('the next sign-in starts with Mail colours', (tester) async {
      await pump(tester);
      hostTheme.value = chatDark;
      mail.value = login;
      await tester.pumpAndSettle();
      await open(tester, 'Chat');
      mail.value = null;
      await tester.pumpAndSettle();
      mail.value = login;
      await tester.pumpAndSettle();
      expect(barTheme(tester).scaffoldBackgroundColor, white);
    });
  });
}
