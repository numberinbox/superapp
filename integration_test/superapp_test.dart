// One account through the whole app on a device, against local servers only.
// Run by dev/superapp.sh in numberinbox/mobile-ci, which prepares the other
// chat user and checks on the server that the reply arrived.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:superapp/feature_assets.dart';
import 'package:superapp/main.dart' as app;
import 'package:superapp/mode_bar.dart';
import 'package:twake_chat/pages/chat/chat_input_row_send_btn.dart';
import 'package:twake_chat/pages/chat/input_bar/input_bar.dart';

/// Ten digits of a +1 number the local server signs in with a fixed code.
const nationalNumber = String.fromEnvironment('TEST_NATIONAL_NUMBER');
const code = String.fromEnvironment('TEST_CODE');

/// What the other chat user just sent.
const greeting = String.fromEnvironment('TEST_GREETING');

const slow = Duration(seconds: 90);

/// Mail and chat keep assets under their own package, as in [SuperAppBinding].
void loadFeatureAssets() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final features = FeatureAssetMessenger(messenger.delegate);
  messenger.setMockMessageHandler(
    'flutter/assets',
    (message) => features.send('flutter/assets', message)!,
  );
}

/// Answers the permission prompts that stand in the way, if any.
Future<void> allowPermissions(PatrolIntegrationTester $) async {
  final native = $.platformAutomator.mobile;
  for (var prompt = 0; prompt < 4; prompt++) {
    if (!await native.isPermissionDialogVisible(
      timeout: const Duration(seconds: 3),
    )) {
      return;
    }
    await native.grantPermissionWhenInUse();
  }
}

Future<void> signIn(PatrolIntegrationTester $) async {
  await $(#otp_country_picker).waitUntilVisible(timeout: slow);
  await $(#otp_country_picker).tap();
  await $(#country_search).enterText('United States');
  await $(#country_US).tap();
  await $(#otp_phone_field).enterText(nationalNumber);
  await $(#otp_send_cta).tap();
  await $(#otp_code_field).waitUntilVisible(timeout: slow);
  await $(#otp_code_field).enterText(code);
  await $(#otp_verify_cta).tap();
  await allowPermissions($);
  await $(ModeBar).waitUntilVisible(timeout: slow);
}

Future<void> openTab(PatrolIntegrationTester $, String name) async {
  await $(ModeBar).$(name).tap(settlePolicy: SettlePolicy.trySettle);
  await allowPermissions($);
}

/// Opens Chat, and closes the tour it shows an account it has not seen here.
Future<void> openChat(PatrolIntegrationTester $) async {
  await openTab($, 'Chat');
  final close = $(const Key('personalize-close'));
  try {
    await close.waitUntilVisible(timeout: const Duration(seconds: 30));
  } on WaitUntilVisibleTimeoutException {
    return;
  }
  await close.tap(settlePolicy: SettlePolicy.trySettle);
}

void main() {
  patrolTest(
    'one sign-in serves mail and chat, and chat survives signing out',
    ($) async {
      expect(nationalNumber, isNotEmpty, reason: 'run through dev/superapp.sh');
      loadFeatureAssets();
      await app.startSuperApp();

      await signIn($);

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
