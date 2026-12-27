import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/one_sign_in.dart';

String login(String number) =>
    'Basic ${base64Encode(utf8.encode('$number@numberinbox.test:app-password'))}';

class FakeChat implements ChatAccount {
  FakeChat([this.userId]);

  @override
  String? userId;
  final calls = <String>[];
  bool fails = false;
  bool signOutFails = false;
  Completer<void>? hold;
  void Function()? _signedOut;

  @override
  void onSignedOut(void Function() listener) => _signedOut = listener;

  /// The chat server ends the session.
  void endSession() {
    userId = null;
    _signedOut!();
  }

  @override
  Future<void> signIn(String mailLogin) async {
    final number = phoneNumberOf(mailLogin);
    calls.add('in $number');
    await hold?.future;
    if (fails) throw StateError('offline');
    userId = '@$number:numberinbox.test';
  }

  @override
  Future<void> signOut() async {
    calls.add('out');
    if (signOutFails) throw StateError('offline');
    userId = null;
    _signedOut?.call();
  }
}

void main() {
  const a = '+12125550123';
  const b = '+12125550124';
  late ValueNotifier<String?> mail;

  (OneSignIn, FakeChat) start([String? chatUser]) {
    mail = ValueNotifier(null);
    final chat = FakeChat(chatUser);
    return (OneSignIn(mailLogin: mail, chat: Future.value(chat)), chat);
  }

  test('signing in to mail signs in to chat with the same number', () async {
    final (one, chat) = start();
    mail.value = login(a);
    expect(one.status, ChatStatus.connecting);
    await one.settled;
    expect(chat.userId, '@$a:numberinbox.test');
    expect(one.status, ChatStatus.ready);
  });

  test('a restart keeps the chat session', () async {
    final (one, chat) = start('@$a:numberinbox.test');
    mail.value = login(a);
    await one.settled;
    expect(chat.calls, isEmpty);
    expect(one.status, ChatStatus.ready);
  });

  test('signing out of mail signs out of chat', () async {
    final (one, chat) = start();
    mail.value = login(a);
    await one.settled;
    mail.value = null;
    await one.settled;
    expect(chat.userId, isNull);
    expect(one.status, ChatStatus.signedOut);
  });

  test('another number never gets the previous chat', () async {
    final (one, chat) = start('@$a:numberinbox.test');
    mail.value = login(b);
    await one.settled;
    expect(chat.calls, ['out', 'in $b']);
    expect(chat.userId, '@$b:numberinbox.test');
  });

  test('signing out while chat is connecting ends signed out', () async {
    final (one, chat) = start();
    chat.hold = Completer();
    mail.value = login(a);
    await pumpEventQueue();
    mail.value = null;
    chat.hold!.complete();
    await one.settled;
    expect(chat.userId, isNull);
    expect(one.status, ChatStatus.signedOut);
  });

  test('a chat session ended by the server is opened again', () async {
    final (one, chat) = start();
    mail.value = login(a);
    await one.settled;
    chat.endSession();
    expect(one.status, ChatStatus.connecting);
    await one.settled;
    expect(chat.calls, ['in $a', 'in $a']);
    expect(one.status, ChatStatus.ready);
  });

  test('signing out of mail does not open chat again', () async {
    final (one, chat) = start();
    mail.value = login(a);
    await one.settled;
    mail.value = null;
    await one.settled;
    await pumpEventQueue();
    expect(chat.calls, ['in $a', 'out']);
    expect(one.status, ChatStatus.signedOut);
  });

  test('a session that ends after dispose is left alone', () async {
    final (one, chat) = start();
    mail.value = login(a);
    await one.settled;
    one.dispose();
    chat.endSession();
    await pumpEventQueue();
    expect(chat.calls, ['in $a']);
  });

  test('a failure can be retried', () async {
    final (one, chat) = start();
    chat.fails = true;
    mail.value = login(a);
    await one.settled;
    expect(one.status, ChatStatus.failed);
    chat.fails = false;
    one.retry();
    await one.settled;
    expect(one.status, ChatStatus.ready);
  });

  test('A, sign out and B in quick order ends as B only', () async {
    final (one, chat) = start();
    chat.hold = Completer();
    mail.value = login(a);
    await pumpEventQueue();
    mail.value = null;
    mail.value = login(b);
    chat.hold!.complete();
    await one.settled;
    expect(chat.calls, ['in $a', 'out', 'in $b']);
    expect(chat.userId, '@$b:numberinbox.test');
    expect(one.status, ChatStatus.ready);
  });

  test('only the last of several waiting changes is applied', () async {
    final (one, chat) = start();
    mail.value = login(a);
    mail.value = null;
    mail.value = login(b);
    await one.settled;
    expect(chat.calls, ['in $b']);
  });

  test('a refreshed login of the same number keeps the session', () async {
    final (one, chat) = start();
    mail.value = login(a);
    await one.settled;
    mail.value =
        'Basic ${base64Encode(utf8.encode('$a@numberinbox.test:rotated'))}';
    await one.settled;
    expect(chat.calls, ['in $a']);
    expect(one.status, ChatStatus.ready);
  });

  test('a number that starts like another is a different person', () async {
    final (one, chat) = start('@${a}9:numberinbox.test');
    mail.value = login(a);
    await one.settled;
    expect(chat.calls, ['out', 'in $a']);
  });

  test('a failed chat sign-out is tried again for the next number', () async {
    final (one, chat) = start();
    mail.value = login(a);
    await one.settled;
    chat.signOutFails = true;
    mail.value = null;
    await one.settled;
    expect(one.status, ChatStatus.signedOut);

    mail.value = login(b);
    await one.settled;
    expect(one.status, ChatStatus.failed, reason: 'A is still signed in');

    chat.signOutFails = false;
    one.retry();
    await one.settled;
    expect(chat.userId, '@$b:numberinbox.test');
    expect(one.status, ChatStatus.ready);
  });

  test('signed out at start, a leftover chat session is closed', () async {
    final (one, chat) = start('@$a:numberinbox.test');
    one.retry();
    await one.settled;
    expect(chat.calls, ['out']);
    expect(one.status, ChatStatus.signedOut);
  });

  test('chat that never starts is a failure, not a crash', () async {
    final mail = ValueNotifier<String?>(null);
    final broken = Completer<ChatAccount>()
      ..future.ignore()
      ..completeError(StateError('no chat'));
    final one = OneSignIn(mailLogin: mail, chat: broken.future);
    mail.value = login(a);
    await one.settled;
    expect(one.status, ChatStatus.failed);
    mail.value = null;
    await one.settled;
    expect(one.status, ChatStatus.signedOut);
  });

  test('listeners hear every status once per change', () async {
    final (one, _) = start();
    final heard = <ChatStatus>[];
    one.addListener(() => heard.add(one.status));
    mail.value = login(a);
    await one.settled;
    expect(heard, [ChatStatus.connecting, ChatStatus.ready]);
  });

  test('nothing is reported after dispose', () async {
    final (one, chat) = start();
    chat.hold = Completer();
    mail.value = login(a);
    await pumpEventQueue();
    one.dispose();
    chat.hold!.complete();
    await one.settled;
    mail.value = login(b);
    await pumpEventQueue();
    expect(chat.calls, ['in $a']);
  });

  test('a failure logs its type and never the login', () async {
    final lines = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    addTearDown(() => debugPrint = original);
    final (one, chat) = start();
    chat.fails = true;
    mail.value = login(a);
    await one.settled;
    expect(lines, ['OneSignIn: chat sign-in failed: StateError']);
  });

  group('phoneNumberOf', () {
    test('reads the number of the mailbox login', () {
      expect(phoneNumberOf(login(a)), a);
    });

    test('keeps a password with a colon and an at sign out of it', () {
      final header = base64Encode(utf8.encode('$a@numberinbox.test:p:w@d'));
      expect(phoneNumberOf('Basic $header'), a);
    });

    test('a broken login fails chat only', () async {
      final (one, chat) = start();
      mail.value = 'Basic not base64!';
      await one.settled;
      expect(one.status, ChatStatus.failed);
      expect(chat.userId, isNull);
    });
  });
}
