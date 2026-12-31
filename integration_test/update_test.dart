// The app after updating over the released one, with no new sign-in.
// `dev/superapp.sh update` in numberinbox/mobile-ci signs in to the released app,
// sends one more chat message and mail, then runs this over it.
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:superapp/main.dart' as app;
import 'package:superapp/mode_bar.dart';

import 'steps.dart';

/// Sent after the released app's test, as a chat message and a mail's subject.
const afterUpdate = String.fromEnvironment('TEST_AFTER_UPDATE');

void main() {
  patrolTest(
    'mail and chat stay signed in after an update',
    // It needs the released app's sign-in, so a plain run leaves it out.
    skip: afterUpdate.isEmpty,
    ($) async {
      loadFeatureAssets();
      await app.startSuperApp();
      await allowPermissions($);
      await $(ModeBar).waitUntilVisible(timeout: slow);
      expect($(#otp_phone_field), findsNothing);

      await openTab($, 'Mail');
      await mailWithSubject($, greeting).waitUntilVisible(timeout: slow);
      await mailWithSubject($, afterUpdate).waitUntilVisible(timeout: slow);

      await openChat($);
      final latest = find.textContaining(afterUpdate);
      await $(latest).waitUntilVisible(timeout: slow);
      await $(latest).tap(settlePolicy: SettlePolicy.trySettle);
      await $(find.textContaining(greeting)).waitUntilVisible(timeout: slow);
    },
  );
}
