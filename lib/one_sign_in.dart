import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// What the superapp needs from the chat feature.
abstract interface class ChatAccount {
  /// `@+12125550123:server`, or null when signed out.
  String? get userId;
  Future<void> signIn(String mailLogin);
  Future<void> signOut();

  /// Calls [listener] when chat is signed out, whoever did it.
  void onSignedOut(void Function() listener);
}

enum ChatStatus { signedOut, connecting, ready, failed }

/// Keeps chat signed in as the phone number that is signed in to mail.
///
/// Changes run one at a time and only the latest one matters, so a quick
/// sign-out and sign-in cannot leave the previous person's chat open.
class OneSignIn extends ChangeNotifier {
  OneSignIn({required this.mailLogin, required this.chat}) {
    mailLogin.addListener(_changed);
    chat.then((account) => account.onSignedOut(_chatEnded)).ignore();
  }

  final ValueListenable<String?> mailLogin;

  /// Resolves once the chat app is mounted.
  final Future<ChatAccount> chat;

  ChatStatus _status = ChatStatus.signedOut;
  ChatStatus get status => _status;

  bool get signedIn => mailLogin.value != null;

  Future<void> _work = Future.value();
  int _latest = 0;
  bool _disposed = false;

  /// Completes when the changes so far have been applied.
  @visibleForTesting
  Future<void> get settled => _work;

  void retry() => _changed();

  /// The chat server ended the session. Signing in again needs no phone code.
  void _chatEnded() {
    if (!_disposed && _status == ChatStatus.ready) _changed();
  }

  void _changed() {
    final change = ++_latest;
    _set(signedIn ? ChatStatus.connecting : ChatStatus.signedOut);
    _work = _work.then((_) => _apply(change));
  }

  Future<void> _apply(int change) async {
    if (change != _latest) return;
    final login = mailLogin.value;
    try {
      final account = await chat;
      final current = account.userId;
      if (current != null && (login == null || !_sameNumber(current, login))) {
        await account.signOut();
      }
      if (login == null || change != _latest) return;
      if (account.userId == null) await account.signIn(login);
      if (change == _latest) _set(ChatStatus.ready);
    } catch (error) {
      // The type only: the error can carry the request and its credentials.
      debugPrint('OneSignIn: chat sign-in failed: ${error.runtimeType}');
      if (change == _latest) {
        _set(login == null ? ChatStatus.signedOut : ChatStatus.failed);
      }
    }
  }

  void _set(ChatStatus status) {
    if (_disposed) return;
    _status = status;
    notifyListeners();
  }

  static bool _sameNumber(String userId, String login) =>
      userId.startsWith('@${phoneNumberOf(login)}:');

  @override
  void dispose() {
    _disposed = true;
    mailLogin.removeListener(_changed);
    super.dispose();
  }
}

/// The number in a mailbox `Basic` header, whose user is `<number>@<domain>`.
String phoneNumberOf(String login) => utf8
    .decode(base64Decode(login.substring('Basic '.length)))
    .split(':')
    .first
    .split('@')
    .first;
