import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/main.dart';
import 'package:tmail_ui_user/features/numberinbox/chat_pass_client.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';

class _FakeHostSignIn extends Fake implements HostSignIn {
  final calls = <String>[];

  @override
  String? userId;

  @override
  Future<void> signIn({required Uri homeserver, required String token}) async =>
      calls.add('in $homeserver $token');

  @override
  void onSignedOut(void Function() listener) => listener();

  @override
  Future<void> signOut() async => calls.add('out');
}

class _FakePasses extends Fake implements ChatPassClient {
  final asked = <String>[];
  bool refused = false;

  @override
  Future<ChatPass> request(String authorization) async {
    asked.add(authorization);
    if (refused) throw StateError('401');
    return ChatPass(
      homeserverUrl: Uri.parse('https://chat.numberinbox.test'),
      token: 'pass',
    );
  }
}

void main() {
  late _FakeHostSignIn chat;
  late _FakePasses passes;
  late TwakeChatAccount account;

  setUp(() {
    chat = _FakeHostSignIn();
    passes = _FakePasses();
    account = TwakeChatAccount(chat, passes: passes);
  });

  test('swaps the mail login for a pass and signs in with it', () async {
    await account.signIn('Basic login');
    expect(passes.asked, ['Basic login']);
    expect(chat.calls, ['in https://chat.numberinbox.test pass']);
  });

  test('a refused pass never reaches chat', () async {
    passes.refused = true;
    await expectLater(account.signIn('Basic login'), throwsStateError);
    expect(chat.calls, isEmpty);
  });

  test('passes on that chat was signed out', () {
    var gone = 0;
    account.onSignedOut(() => gone++);
    expect(gone, 1);
  });

  test('reports the chat account and signs it out', () async {
    expect(account.userId, isNull);
    chat.userId = '@+12125550123:numberinbox.test';
    expect(account.userId, '@+12125550123:numberinbox.test');
    await account.signOut();
    expect(chat.calls, ['out']);
  });

  group('the pass chat shows when asked again who is asking', () {
    test('is a fresh one for the current mail login', () async {
      expect(await freshChatPass(passes, 'Basic login'), 'pass');
      expect(passes.asked, ['Basic login']);
    });

    test('is not asked for when signed out', () async {
      await expectLater(freshChatPass(passes, null), throwsStateError);
      expect(passes.asked, isEmpty);
    });
  });
}
