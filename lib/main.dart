import 'dart:async';
import 'dart:io';

import 'package:core/presentation/utils/theme_utils.dart';
import 'package:core/utils/config/env_loader.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart'
    show
        CalendarFailure,
        CalendarStore,
        PluginReminderDevice,
        ReminderKeeper,
        TaskDraft,
        reminderEventId;
import 'package:model/numberinbox/person_name.dart' as mail_names;
import 'package:numberinbox_docs/numberinbox_docs.dart' show DocsStore;
import 'package:superapp/calendar_tab.dart';
import 'package:superapp/crash_reports.dart';
import 'package:superapp/docs_tab.dart';
import 'package:superapp/feature_assets.dart';
import 'package:superapp/suite_brand.dart';
import 'package:tmail_ui_user/features/numberinbox/entry_branding.dart';
import 'package:superapp/features/recovery_key_store.dart';
import 'package:superapp/mode_bar.dart';
import 'package:superapp/notification_taps.dart';
import 'package:superapp/one_sign_in.dart';
import 'package:superapp/people_names.dart';
import 'package:superapp/visible_back.dart';
import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';
import 'package:tmail_ui_user/features/numberinbox/chat_pass_client.dart';
import 'package:tmail_ui_user/features/numberinbox/mail_login.dart';
import 'package:tmail_ui_user/features/numberinbox/mail_sign_out.dart';
import 'package:tmail_ui_user/features/numberinbox/task_link.dart'
    as mail_tasks;
import 'package:tmail_ui_user/features/push_notification/presentation/config/fcm_configuration.dart';
import 'package:tmail_ui_user/main.dart' as mail;
import 'package:tmail_ui_user/main/main_entry.dart' as mail_entry;
import 'package:tmail_ui_user/main/utils/app_config.dart';
import 'package:tmail_ui_user/main/utils/ios_notification_manager.dart';
import 'package:twake_chat/config/app_config.dart' as chat_config;
import 'package:twake_chat/embedding/host_call.dart';
import 'package:twake_chat/embedding/host_sign_in.dart';
import 'package:twake_chat/embedding/host_tasks.dart' as chat_tasks;
import 'package:twake_chat/embedding/host_theme.dart';
import 'package:twake_chat/embedding/person_name.dart' as chat_names;
import 'package:twake_chat/main.dart' as chat;
import 'package:twake_chat/utils/android_call_screen.dart';

/// Opens the mail fork and the chat fork in one process, with one sign-in.
Future<void> main() async {
  SuperAppBinding();
  await startCrashReports();
  await startSuperApp();
}

/// Everything but the binding, which a device test brings itself.
Future<void> startSuperApp() async {
  useOurPushGateway();
  final openTab = ValueNotifier<int?>(null);
  followTaps(openTab);
  final openEvent = ValueNotifier<String?>(null);
  final newTask = ValueNotifier<TaskDraft?>(null);
  makeTasksWith(newTask);
  giveNames(peopleNames);
  // Chat asks Firebase for its token, maybe before mail has signed in.
  if (Platform.isIOS) await FcmConfiguration.initialize();
  if (Platform.isAndroid) {
    // The library sets itself up on first use: ours goes on top of that.
    FlutterLocalNotificationsPlugin();
    FlutterLocalNotificationsPlatform.instance = SharedNotifications(
      (isChat) => openTab.value = isChat ? 1 : 0,
      onReminder: (event) => openEvent.value = event,
    );
  }
  if (Platform.isIOS) {
    FlutterLocalNotificationsPlugin();
    FlutterLocalNotificationsPlatform.instance = SharedIosNotifications(
      (event) => openEvent.value = event,
    );
  }
  // One sign-out: mail signs out, and chat follows it.
  hostSignOut = signOutOfMail;
  hostRecoveryWords = RecoveryKeyStore(_api(), mailLogin);
  hostKeychainGroup = AppConfig.iOSKeychainSharingGroupId;
  hostChatPass = () => freshChatPass(ChatPassClient(_api()), mailLogin.value);
  final chatAccount = Completer<ChatAccount>();
  final messages = Completer<chat_tasks.HostTasks>();
  final calendarClient = CalendarClient(Dio());
  final oneSignIn = OneSignIn(mailLogin: mailLogin, chat: chatAccount.future);
  await openApps(
    startMail: startMail,
    startChat: () => startChat(chatAccount, messages),
    show: (mail, chat) {
      runApp(
        SuperApp(
          oneSignIn: oneSignIn,
          startMail: mail,
          startChat: chat,
          calendar: (login) => mailCalendarStore(calendarClient, login),
          docs: docsStore,
          openTab: openTab,
          openEvent: openEvent,
          names: peopleNames,
          newTask: newTask,
          openEmail: mail_tasks.openLinkedEmail,
          openMessage: (link) async => (await messages.future).open(link),
          reminders: ReminderKeeper(
            PluginReminderDevice(icon: 'notification_icon'),
          ),
        ),
      );
      unawaited(
        openLaunchTab(openTab, openEvent, localTabs: Platform.isAndroid),
      );
    },
    // Android starts the app for a chat notification, with no screen.
    waitForScreen: Platform.isAndroid,
  );
}

/// A tapped notification is opened by its own app: each says which to show.
/// Android's local ones are told apart where they are shared.
void followTaps(ValueNotifier<int?> openTab) {
  hostMailOpened = () => openTab.value = 0;
  hostChatOpened = () => openTab.value = 1;
}

/// Mail and chat show people as the phone knows them.
void giveNames(PeopleNames names) {
  mail_names.hostPersonName = chat_names.hostPersonName = names.nameOf;
  mail_names.hostCountryChosen = chat_names.hostCountryChosen = names.choose;
  names.follow();
  unawaited(names.load());
}

/// "Make a task" in mail and in chat fills in the calendar's task form.
void makeTasksWith(ValueNotifier<TaskDraft?> newTask) {
  void make(String title, String link) =>
      newTask.value = (title: title, link: link);
  mail_tasks.hostMakeTask = make;
  chat_tasks.hostMakeTask = make;
}

/// A notification that opened the app is not reported as a tap.
/// Mail's and chat's own, told by [localTabs], are local ones on Android only.
Future<void> openLaunchTab(
  ValueNotifier<int?> openTab,
  ValueNotifier<String?> openEvent, {
  required bool localTabs,
}) async {
  final platform = FlutterLocalNotificationsPlatform.instance;
  final launch = platform is ReminderLaunches
      ? await (platform as ReminderLaunches).launchWithReminders()
      : await FlutterLocalNotificationsPlugin()
            .getNotificationAppLaunchDetails();
  if (launch?.didNotificationLaunchApp != true) return;
  final payload = launch?.notificationResponse?.payload;
  if (reminderEventId(payload) case final event?) {
    openEvent.value = event;
  } else if (localTabs) {
    openTab.value = isChatNotification(payload) ? 1 : 0;
  }
}

/// Starts mail, then chat, and [show]s them once there is a screen. Without one
/// chat only serves the notification that started the app.
Future<void> openApps({
  required Future<Widget> Function() startMail,
  required Future<Widget> Function() startChat,
  required void Function(
    Future<Widget> Function() mail,
    Future<Widget> Function() chat,
  )
  show,
  required bool waitForScreen,
  void Function(Object error, StackTrace stack) report = reportCrash,
}) async {
  final mail = startMail()..ignore();
  final mailDone = mail.then<void>((_) {}, onError: report);
  final chat = mailDone.then((_) => startChat())..ignore();
  chat.then<void>((_) {}, onError: report).ignore();
  if (waitForScreen) await _untilShown();
  show(() => mail, () => chat);
}

Future<void> _untilShown() async {
  if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.detached) {
    return;
  }
  final shown = Completer<void>();
  final listener = AppLifecycleListener(
    onStateChange: (state) {
      if (state != AppLifecycleState.detached && !shown.isCompleted) {
        shown.complete();
      }
    },
  );
  await shown.future;
  listener.dispose();
}

/// Chat registers for notifications with our gateway, which holds our keys,
/// and never with the one built into the fork.
void useOurPushGateway({
  String url = const String.fromEnvironment('PUSH_NOTIFICATIONS_GATEWAY_URL'),
  bool? isIOS,
}) {
  chat_config.AppConfig.pushNotificationsGatewayUrl = url;
  chat_config.AppConfig.pushNotificationsAppId = isIOS ?? Platform.isIOS
      ? 'com.numberinbox.app.ios'
      : 'com.numberinbox.app';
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
  await mail_entry.runTmailPreload(splashMarkAsset: SuiteBrand.markAsset);
  return const EntryBranding(
    markAsset: SuiteBrand.markAsset,
    wordmarkAsset: SuiteBrand.wordmarkAsset,
    actionGradient: SuiteBrand.actionGradient,
    child: mail.TMailApp(),
  );
}

Future<Widget> startChat(
  Completer<ChatAccount> account,
  Completer<chat_tasks.HostTasks> messages,
) async {
  final mounted = Completer<Widget>();
  await chat.initializeApp(
    mount: (app, container) {
      if (mounted.isCompleted) return;
      mounted.complete(app);
      account.complete(TwakeChatAccount(HostSignIn(container)));
      messages.complete(chat_tasks.HostTasks(container));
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
    required this.calendar,
    required this.docs,
    this.openTab,
    this.openEvent,
    this.reminders,
    this.newTask,
    this.openEmail,
    this.openMessage,
    this.names,
  });

  /// Says when a number has a new name.
  final Listenable? names;

  /// A task asked for in mail or chat, filled in on Calendar.
  final ValueNotifier<TaskDraft?>? newTask;

  /// Show what a task came from; false when it is gone.
  final Future<bool> Function(String link)? openEmail;
  final Future<bool> Function(String link)? openMessage;

  final OneSignIn oneSignIn;
  final Future<Widget> Function() startMail;
  final Future<Widget> Function() startChat;

  /// The calendar of a login.
  final CalendarStore Function(String login) calendar;

  /// The documents of a login.
  final DocsStore Function(String login) docs;

  /// The tab a tapped notification asks for.
  final ValueNotifier<int?>? openTab;

  /// The event of a tapped reminder, shown in Calendar.
  final ValueNotifier<String?>? openEvent;
  final ReminderKeeper? reminders;

  @override
  State<SuperApp> createState() => _SuperAppState();
}

class _SuperAppState extends State<SuperApp> with WidgetsBindingObserver {
  int _tab = 0;

  /// The tab a task was asked for on, to go back to.
  int? _taskFrom;
  final _mailKey = GlobalKey();
  final _chatKey = GlobalKey();
  final _calendarKey = GlobalKey();
  final _docsKey = GlobalKey();
  late final Future<Widget> _mail = widget.startMail();
  late final Future<Widget> _chat = widget.startChat();
  String? _login;

  @override
  void initState() {
    super.initState();
    // Before the observers of both apps, which are further down the tree.
    WidgetsBinding.instance.addObserver(this);
    widget.oneSignIn.addListener(_startInMailNextTime);
    widget.names?.addListener(_redraw);
    widget.openTab?.addListener(_openRequestedTab);
    _openRequestedTab();
    widget.openEvent?.addListener(_openReminder);
    _openReminder();
    widget.newTask?.addListener(_openNewTask);
    widget.oneSignIn.mailLogin.addListener(_loginChanged);
    _loginChanged();
    hostCallRinging.addListener(_openCall);
    AndroidCallScreen.isOverLock.addListener(_openCall);
    _chat.whenComplete(() => Timer.run(_drawWhileStopped)).ignore();
  }

  /// A ringing call opens the app behind the lock screen, where Android stops
  /// drawing at once. Chat is drawn anyway, or its call screen never shows.
  /// Its first screen takes several frames, so this goes on for a few seconds,
  /// and ends as soon as Android draws the app again.
  Future<void> _drawWhileStopped() async {
    final binding = WidgetsBinding.instance;
    for (var frame = 0; frame < 50; frame++) {
      if (!mounted || binding.framesEnabled) return;
      binding.scheduleWarmUpFrame();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  bool get _isOverLock => AndroidCallScreen.isOverLock.value;

  /// A call shows inside chat: bring chat up. Over the lock screen nothing
  /// else of the app may be reached.
  void _openCall() => setState(() {
    if (hostCallRinging.value || _isOverLock) _tab = 1;
  });

  void _openRequestedTab() {
    final tab = widget.openTab?.value;
    if (tab == null) return;
    // Taken: the next tap asks again, for the same tab too.
    widget.openTab!.value = null;
    setState(() => _tab = tab);
  }

  void _openReminder() {
    if (widget.openEvent?.value != null) setState(() => _tab = 2);
  }

  void _openNewTask() {
    if (widget.newTask?.value == null) return;
    if (_tab != 2) _taskFrom = _tab;
    setState(() => _tab = 2);
  }

  /// Back to the email or the chat, unless the person has moved on.
  void _leaveNewTask() {
    final from = _taskFrom;
    _taskFrom = null;
    if (from != null && _tab == 2) setState(() => _tab = from);
  }

  Future<bool> _openLink(String link) async {
    final (open, tab) = link.startsWith('matrix:')
        ? (widget.openMessage, 1)
        : (widget.openEmail, 0);
    // Chat that is still signing in knows of no message yet.
    if (open == null ||
        (tab == 1 && widget.oneSignIn.status != ChatStatus.ready)) {
      throw const CalendarFailure('notReady');
    }
    final bool found;
    try {
      found = await open(link);
    } catch (error) {
      // Only the type: the error can name a room or an address.
      throw CalendarFailure('${error.runtimeType}');
    }
    if (found && mounted) setState(() => _tab = tab);
    return found;
  }

  /// Schedules reminders for whoever is signed in, and removes them after.
  void _loginChanged() {
    final before = _login;
    _login = widget.oneSignIn.mailLogin.value;
    if (_login == null) {
      if (before != null) widget.reminders?.clear();
    } else {
      _remind();
    }
  }

  void _remind() {
    final login = _login;
    if (login == null) return;
    widget.reminders?.refresh(widget.calendar(login));
  }

  /// On the way out, for what was answered in Mail, and on the way back, for
  /// what changed elsewhere.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.resumed) {
      _remind();
    }
  }

  /// Mail and chat ask for a name as they draw: draw everything again.
  void _redraw() {
    void redraw(Element element) {
      element.markNeedsBuild();
      element.visitChildren(redraw);
    }

    if (mounted) (context as Element).visitChildren(redraw);
  }

  void _startInMailNextTime() {
    if (!widget.oneSignIn.signedIn) _tab = 0;
  }

  @override
  void dispose() {
    widget.oneSignIn.removeListener(_startInMailNextTime);
    widget.names?.removeListener(_redraw);
    widget.openTab?.removeListener(_openRequestedTab);
    widget.openEvent?.removeListener(_openReminder);
    widget.newTask?.removeListener(_openNewTask);
    widget.oneSignIn.mailLogin.removeListener(_loginChanged);
    hostCallRinging.removeListener(_openCall);
    AndroidCallScreen.isOverLock.removeListener(_openCall);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async {
    if (_isOverLock) {
      final call = _chatKey.currentContext;
      if (call != null) await goBackIn(call);
      return true;
    }
    final tab = widget.oneSignIn.signedIn ? _tab : 0;
    final app = [
      _mailKey,
      _chatKey,
      _calendarKey,
      _docsKey,
    ][tab].currentContext;
    if (app != null && await goBackIn(app)) return true;
    if (tab != 0) {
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
          final tab = _isOverLock
              ? 1
              : signedIn
              ? _tab
              : 0;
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
                CalendarTab(
                  key: _calendarKey,
                  store: widget.calendar,
                  login: widget.oneSignIn.mailLogin,
                  visible: tab == 2,
                  reminders: widget.reminders,
                  openEvent: widget.openEvent,
                  newTask: widget.newTask,
                  onDraftClosed: _leaveNewTask,
                  openLink: _openLink,
                ),
                DocsTab(
                  key: _docsKey,
                  store: widget.docs,
                  login: widget.oneSignIn.mailLogin,
                  visible: tab == 3,
                ),
              ],
            ),
            bottomNavigationBar: signedIn && !_isOverLock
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
  // No app bar here to say what colour the status bar's icons are.
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: BlockSemantics(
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
