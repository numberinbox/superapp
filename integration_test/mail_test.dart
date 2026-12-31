// Opens a mail and replies to it on a device. dev/superapp.sh in
// numberinbox/mobile-ci sends the mail first, and checks on the server that the
// reply arrived.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_view.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';

import 'steps.dart';

void main() {
  patrolTest('a mail that is waiting can be read and answered', ($) async {
    await startSignedIn($);

    final mail = $(EmailTileBuilder).which<EmailTileBuilder>(
      (tile) => tile.presentationEmail.subject == greeting,
    );
    await mail.waitUntilVisible(timeout: slow);
    await mail.tap(settlePolicy: SettlePolicy.trySettle);

    await $(#reply_email_button).waitUntilVisible(timeout: slow);
    await $(#reply_email_button).tap(settlePolicy: SettlePolicy.trySettle);
    await $(ComposerView).waitUntilVisible(timeout: slow);

    // The text is a web page, which only takes text through its controller.
    final composer = $.tester.widget<ComposerView>(find.byType(ComposerView));
    final editor = await waitFor(
      $,
      'the editor',
      () => composer.controller.htmlEditorApi,
    );
    await editor.requestFocusLastChild();
    await editor.insertHtml('from-superapp-test');
    await $(const ValueKey(UiKeys.sendEmailButton))
        .tap(settlePolicy: SettlePolicy.trySettle);

    // Sent, so the composer closes and the mail is there again.
    await waitFor(
      $,
      'the composer to close',
      () => $(ComposerView).exists ? null : true,
    );
    await $(#reply_email_button).waitUntilVisible(timeout: slow);
  });
}
