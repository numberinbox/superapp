import 'package:core/presentation/utils/theme_utils.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:numberinbox_docs/numberinbox_docs.dart';
import 'package:superapp/docs_host.dart';
import 'package:tmail_ui_user/main/utils/app_config.dart';

/// The docs app on the signed-in mailbox's files. Another login starts it
/// again, so nothing of the last one is kept.
class DocsTab extends StatelessWidget {
  const DocsTab({
    super.key,
    required this.store,
    required this.login,
    required this.visible,
  });

  /// The documents of a login.
  final DocsStore Function(String login) store;
  final ValueListenable<String?> login;
  final bool visible;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: login,
    builder: (context, authorization, _) => authorization == null
        ? const SizedBox.shrink()
        : DocsApp(
            key: ValueKey(authorization),
            store: store(authorization),
            theme: ThemeUtils.buildAppTheme(context),
            visible: visible,
            host: const PhoneDocsHost(),
          ),
  );
}

/// The files of the mailbox [login] opens, and the service that edits them.
DocsStore docsStore(String login) => HttpDocsStore(
  Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  ),
  mail: Uri.parse(AppConfig.jmapBaseUrl),
  documents: Uri.parse(
    const String.fromEnvironment(
      'DOCUMENTS_BASE_URL',
      defaultValue: 'https://office.numberinbox.com',
    ),
  ),
  login: login,
  numbers: KeptNumbers(login),
);
