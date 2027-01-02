// Makes a folder with a document in it and shares it with the other test number.
// dev/superapp.sh in numberinbox/mobile-ci then opens and edits it as them.
// The editor itself is not driven here: the test phone's web view may be too old for it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'steps.dart';

const peer = '+12125550191';

void main() {
  patrolTest('a folder with a document is shared with another person', (
    $,
  ) async {
    await startSignedIn($);
    await openTab($, 'Docs');
    final folder = 'Docs ${greeting.split(' ').last}';

    await $(find.byTooltip('New')).waitUntilVisible(timeout: slow);
    await $(find.byTooltip('New')).tap();
    await $('Folder').tap();
    await $(find.byType(TextField)).enterText(folder);
    await $('Create').tap(settlePolicy: SettlePolicy.trySettle);
    await $(folder).waitUntilVisible(timeout: slow);
    await $(folder).tap(settlePolicy: SettlePolicy.trySettle);

    await $(find.byTooltip('New')).tap();
    await $('Document').tap();
    await $(find.byType(TextField)).enterText('Plan');
    await $('Create').tap(settlePolicy: SettlePolicy.trySettle);
    // The editor. Its Share button opens the folder's.
    await $(find.byTooltip('Share')).waitUntilVisible(timeout: slow);
    await $(find.byTooltip('Share')).tap(settlePolicy: SettlePolicy.trySettle);

    await $('Add people').waitUntilVisible(timeout: slow);
    await $('Add people').tap(settlePolicy: SettlePolicy.trySettle);
    await allowPermissions($);
    await $(find.byType(TextField)).enterText(peer);
    await $('Share with $peer').tap();
    await $('Can edit').tap(settlePolicy: SettlePolicy.trySettle);
    await $('Editor').waitUntilVisible(timeout: slow);
  });
}
