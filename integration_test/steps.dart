// What the device tests share. Run them through dev/superapp.sh in
// numberinbox/mobile-ci, against local servers only.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:superapp/feature_assets.dart';
import 'package:superapp/main.dart' as app;
import 'package:superapp/mode_bar.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';

/// Ten digits of a +1 number the local server signs in with a fixed code.
const nationalNumber = String.fromEnvironment('TEST_NATIONAL_NUMBER');
const code = String.fromEnvironment('TEST_CODE');

/// What the other person just sent, as a chat message and as a mail's subject.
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
  await $(Key('tab_$name')).tap(settlePolicy: SettlePolicy.trySettle);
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

/// Starts the app on a fresh install and signs in.
Future<void> startSignedIn(PatrolIntegrationTester $) async {
  expect(nationalNumber, isNotEmpty, reason: 'run through dev/superapp.sh');
  loadFeatureAssets();
  await app.startSuperApp();
  await signIn($);
}

PatrolFinder mailWithSubject(PatrolIntegrationTester $, String subject) => $(
  EmailTileBuilder,
).which<EmailTileBuilder>((tile) => tile.presentationEmail.subject == subject);

/// What [probe] returns once it is not null.
Future<T> waitFor<T>(
  PatrolIntegrationTester $,
  String what,
  T? Function() probe,
) async {
  final deadline = DateTime.now().add(slow);
  while (true) {
    final result = probe();
    if (result != null) return result;
    if (DateTime.now().isAfter(deadline)) fail('waited too long for $what');
    await $.pump(const Duration(milliseconds: 200));
  }
}
