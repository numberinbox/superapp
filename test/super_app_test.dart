import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/main.dart';
import 'package:superapp/mode_bar.dart';
import 'package:superapp/one_sign_in.dart';
import 'package:twake_chat/embedding/host_theme.dart';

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

void main() {
  late ValueNotifier<String?> mail;
  late FakeChat chat;

  Future<void> pump(
    WidgetTester tester, {
    Future<Widget> Function()? startMail,
    Future<Widget> Function()? startChat,
  }) async {
    mail = ValueNotifier(null);
    chat = FakeChat();
    await tester.pumpWidget(
      SuperApp(
        oneSignIn: OneSignIn(mailLogin: mail, chat: Future.value(chat)),
        startMail: startMail ?? () async => feature('mail'),
        startChat: startChat ?? () async => feature('chat'),
      ),
    );
    await tester.pumpAndSettle();
  }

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
    await tester.tap(find.text('Chat'));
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
    await tester.tap(find.text('Chat'));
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
    await tester.tap(find.text('Chat'));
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
    await tester.tap(find.text('Chat'));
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
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('chat home'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Mail'));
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
    await tester.tap(find.text('Chat'));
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
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('chat home').hitTestable(), findsOneWidget);
  });

  testWidgets('chat that cannot start leaves mail usable', (tester) async {
    await pump(tester, startChat: () async => throw StateError('chat broke'));
    mail.value = login;
    await tester.pumpAndSettle();
    expect(find.text('mail home').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chat failed to start'), findsOneWidget);
  });

  testWidgets('chat starts only after mail has started', (tester) async {
    final mailStarted = Completer<Widget>();
    var chatStarts = 0;
    mail = ValueNotifier(null);
    chat = FakeChat();
    await tester.pumpWidget(
      SuperApp(
        oneSignIn: OneSignIn(mailLogin: mail, chat: Future.value(chat)),
        startMail: () => mailStarted.future,
        startChat: () async {
          chatStarts++;
          return feature('chat');
        },
      ),
    );
    await tester.pump();
    expect(chatStarts, 0);
    mailStarted.complete(feature('mail'));
    await tester.pumpAndSettle();
    expect(chatStarts, 1);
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
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('chat home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();
    expect(find.text('mail details').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('chat details').hitTestable(), findsOneWidget);
  });

  testWidgets('the next sign-in starts in Mail', (tester) async {
    await pump(tester);
    mail.value = login;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat'));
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
      await tester.tap(find.text(tab));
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

    testWidgets('before chat has a theme it uses Mail colours', (tester) async {
      await pump(tester);
      mail.value = login;
      await tester.pumpAndSettle();
      await open(tester, 'Chat');
      expect(barTheme(tester).scaffoldBackgroundColor, white);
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
