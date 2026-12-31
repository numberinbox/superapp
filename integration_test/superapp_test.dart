// One account through the whole app on a device, against local servers only.
// Run by dev/superapp.sh in numberinbox/mobile-ci, which prepares the other
// chat user and checks on the server that the reply arrived.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:twake_chat/pages/chat/chat_input_row_send_btn.dart';
import 'package:twake_chat/pages/chat/input_bar/input_bar.dart';

import 'steps.dart';

void main() {
  patrolTest(
    'one sign-in serves mail and chat, and chat survives signing out',
    ($) async {
      await startSignedIn($);

      // Chat opens with no sign-in of its own.
      await openChat($);
      final received = find.textContaining(greeting);
      await $(received).waitUntilVisible(timeout: slow);
      expect($(#otp_phone_field), findsNothing);

      final reply =
          'from-superapp-test ${DateTime.now().microsecondsSinceEpoch}';
      await $(received).tap(settlePolicy: SettlePolicy.trySettle);
      await $(InputBar).$(TextField).enterText(reply);
      await $(ChatInputRowSendBtn).tap(settlePolicy: SettlePolicy.trySettle);
      await $(find.textContaining(reply)).waitUntilVisible(timeout: slow);

      // Back to the list, then sign out from mail.
      await $.platformAutomator.android.pressBack();
      await openTab($, 'Mail');
      await $(#mobileMailboxMenuButton).tap();
      await $(#userAvatar).tap();
      await $('Sign out').scrollTo().tap();
      await $('Yes, Log out').tap(settlePolicy: SettlePolicy.trySettle);

      await signIn($);
      await openChat($);
      await $(find.textContaining(reply)).waitUntilVisible(timeout: slow);
    },
  );
}
