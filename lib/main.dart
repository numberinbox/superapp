import 'dart:async';
import 'dart:io';

import 'package:core/presentation/utils/theme_utils.dart';
import 'package:core/utils/config/env_loader.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:superapp/feature_assets.dart';
import 'package:superapp/features/recovery_key_store.dart';
import 'package:superapp/mode_bar.dart';
import 'package:superapp/one_sign_in.dart';
import 'package:superapp/visible_back.dart';
import 'package:tmail_ui_user/features/caching/config/hive_cache_config.dart';
import 'package:tmail_ui_user/features/numberinbox/chat_pass_client.dart';
import 'package:tmail_ui_user/features/numberinbox/mail_login.dart';
import 'package:tmail_ui_user/features/numberinbox/mail_sign_out.dart';
import 'package:tmail_ui_user/main.dart' as mail;
import 'package:tmail_ui_user/main/main_entry.dart' as mail_entry;
import 'package:tmail_ui_user/main/utils/app_config.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';
import 'package:twake_chat/embedding/host_theme.dart';
import 'package:twake_chat/main.dart' as chat;

/// Opens the mail fork and the chat fork in one process, with one sign-in.
Future<void> main() async {
  SuperAppBinding();
  // One sign-out: mail signs out, and chat follows it.
  hostSignOut = signOutOfMail;
  hostRecoveryWords = RecoveryKeyStore(_api(), mailLogin);
  hostKeychainGroup = AppConfig.iOSKeychainSharingGroupId;
  hostChatPass = () => freshChatPass(ChatPassClient(_api()), mailLogin.value);
  final chatAccount = Completer<ChatAccount>();
  final oneSignIn = OneSignIn(mailLogin: mailLogin, chat: chatAccount.future);
  runApp(
    SuperApp(
      oneSignIn: oneSignIn,
      startMail: startMail,
      startChat: () => startChat(chatAccount),
    ),
  );
}

/// What chat shows its server when asked again who is asking.
Future<String> freshChatPass(ChatPassClient passes, String? mailLogin) async {
  if (mailLogin == null) throw StateError('signed out');
  return (await passes.request(mailLogin)).token;
}

Dio _api() => Dio(
  BaseOptions(
    baseUrl: AppConfig.apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 15),
  ),
);

Future<Widget> startMail() async {
  await EnvLoader.loadEnvFile();
  if (Platform.isLinux) {
    // Trial only: the mail fork picks a database path on Android and iOS alone.
    final directory = await getApplicationSupportDirectory();
    await HiveCacheConfig.instance.initializeDatabase(
      databasePath: '${directory.path}/mail',
    );
  }
  await mail_entry.runTmailPreload();
  return const mail.TMailApp();
}

Future<Widget> startChat(Completer<ChatAccount> account) async {
  final mounted = Completer<Widget>();
  await chat.initializeApp(
    mount: (app, container) {
      if (mounted.isCompleted) return;
      mounted.complete(app);
      account.complete(TwakeChatAccount(HostSignIn(container)));
    },
  );
  return mounted.future;
}

class TwakeChatAccount implements ChatAccount {
  TwakeChatAccount(this._chat, {ChatPassClient? passes})
    : _passes = passes ?? ChatPassClient(_api());

  final HostSignIn _chat;
  final ChatPassClient _passes;

  @override
  String? get userId => _chat.userId;

  @override
  Future<void> signIn(String mailLogin) async {
    final pass = await _passes.request(mailLogin);
    await _chat.signIn(homeserver: pass.homeserverUrl, token: pass.token);
  }

  @override
  Future<void> signOut() => _chat.signOut();

  @override
  void onSignedOut(void Function() listener) => _chat.onSignedOut(listener);
}

class SuperApp extends StatefulWidget {
  const SuperApp({
    super.key,
    required this.oneSignIn,
    required this.startMail,
    required this.startChat,
  });

  final OneSignIn oneSignIn;
  final Future<Widget> Function() startMail;
  final Future<Widget> Function() startChat;

  @override
  State<SuperApp> createState() => _SuperAppState();
}

class _SuperAppState extends State<SuperApp> with WidgetsBindingObserver {
  int _tab = 0;
  final _mailKey = GlobalKey();
  final _chatKey = GlobalKey();
  late final Future<Widget> _mail = widget.startMail();
  late final Future<Widget> _chat = _mail
      .then<void>((_) {}, onError: (_) {})
      .then((_) => widget.startChat());

  @override
  void initState() {
    super.initState();
    // Before the observers of both apps, which are further down the tree.
    WidgetsBinding.instance.addObserver(this);
    widget.oneSignIn.addListener(_startInMailNextTime);
  }

  void _startInMailNextTime() {
    if (!widget.oneSignIn.signedIn) _tab = 0;
  }

  @override
  void dispose() {
    widget.oneSignIn.removeListener(_startInMailNextTime);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async {
    final inChat = widget.oneSignIn.signedIn && _tab == 1;
    final app = (inChat ? _chatKey : _mailKey).currentContext;
    if (app != null && await goBackIn(app)) return true;
    if (inChat) {
      if (mounted) setState(() => _tab = 0);
    } else {
      await SystemNavigator.pop();
    }
    // Always handled: else the hidden app is asked next.
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      // No `home`: that would add a navigator above both apps, and what they
      // open on their root navigator would lose their theme and translations.
      builder: (context, _) => ListenableBuilder(
        listenable: Listenable.merge([widget.oneSignIn, hostTheme]),
        builder: (context, _) {
          // Signed out there is only the phone-number screen.
          final signedIn = widget.oneSignIn.signedIn;
          final tab = signedIn ? _tab : 0;
          // What is drawn around the apps looks like the one on screen. Mail
          // is always light.
          final theme =
              (tab == 1 ? hostTheme.value : null) ??
              ThemeUtils.buildAppTheme(context);
          return Scaffold(
            backgroundColor: theme.scaffoldBackgroundColor,
            body: IndexedStack(
              index: tab,
              children: [
                _Feature(
                  key: _mailKey,
                  name: 'Mail',
                  package: 'tmail_ui_user',
                  app: _mail,
                ),
                Stack(
                  fit: StackFit.expand,
                  children: [
                    _Feature(
                      key: _chatKey,
                      name: 'Chat',
                      package: 'twake_chat',
                      app: _chat,
                    ),
                    // Covers the chat fork's own sign-in screen.
                    if (widget.oneSignIn.status != ChatStatus.ready)
                      Theme(
                        data: theme,
                        child: ChatConnecting(
                          status: widget.oneSignIn.status,
                          onRetry: widget.oneSignIn.retry,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            bottomNavigationBar: signedIn
                ? ModeBar(
                    theme: theme,
                    selectedIndex: tab,
                    onSelected: (tab) => setState(() => _tab = tab),
                  )
                : null,
          );
        },
      ),
    );
  }
}

class ChatConnecting extends StatelessWidget {
  const ChatConnecting({
    super.key,
    required this.status,
    required this.onRetry,
  });

  final ChatStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => BlockSemantics(
    child: ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: status == ChatStatus.failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Chat couldn't connect."),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                ],
              )
            : status == ChatStatus.connecting
            ? const CircularProgressIndicator()
            // Hidden: nothing may animate in the background.
            : null,
      ),
    ),
  );
}

/// A feature that fails to start shows its error and leaves the other usable.
class _Feature extends StatelessWidget {
  const _Feature({
    super.key,
    required this.name,
    required this.package,
    required this.app,
  });

  final String name;
  final String package;
  final Future<Widget> app;

  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
    future: app,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        debugPrint('$name failed: ${snapshot.error}\n${snapshot.stackTrace}');
        return Center(child: Text('$name failed to start: ${snapshot.error}'));
      }
      final app = snapshot.data;
      if (app == null) return const Center(child: CircularProgressIndicator());
      return DefaultAssetBundle(
        bundle: FeatureAssetBundle(package),
        child: app,
      );
    },
  );
}
