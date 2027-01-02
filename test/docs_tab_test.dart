import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberinbox_docs/numberinbox_docs.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superapp/docs_host.dart';
import 'package:superapp/docs_tab.dart';

import 'fake_docs.dart';

void main() {
  testWidgets('the next login sees nothing of the last one', (tester) async {
    final server = FakeDocs();
    final login = ValueNotifier<String?>('Basic first');
    server.folders[''] = [
      const DocFile(id: 't', accountId: 'b', name: 'Trips', isFolder: true),
    ];
    server.folders['Trips'] = [
      const DocFile(id: 'p', accountId: 'b', name: 'Plan.docx'),
    ];
    await tester.pumpWidget(
      DocsTab(store: server.call, login: login, visible: true),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(find.text('Plan.docx'), findsOneWidget);
    login.value = null;
    await tester.pumpAndSettle();
    expect(find.text('Plan.docx'), findsNothing);
    server.folders.clear();
    login.value = 'Basic second';
    await tester.pumpAndSettle();
    expect(find.text('Plan.docx'), findsNothing);
    expect(find.text('Trips'), findsNothing);
    expect(find.text('No documents yet'), findsOneWidget);
    expect(server.logins.last, 'Basic second');
  });

  test('numbers are kept for each login, without its password', () async {
    SharedPreferences.setMockInitialValues({});
    String login(String user) =>
        'Basic ${base64.encode(utf8.encode('$user:secret'))}';
    await KeptNumbers(login('+1a@x')).save('c', '+12125550101');
    await KeptNumbers(login('+1a@x')).save('d', '+12125550102');
    expect(await KeptNumbers(login('+1a@x')).read(), {
      'c': '+12125550101',
      'd': '+12125550102',
    });
    expect(await KeptNumbers(login('+1b@x')).read(), isEmpty);
    final keys = (await SharedPreferences.getInstance()).getKeys();
    expect(keys.single, isNot(contains('secret')));
  });

  test('numbers with a country are understood, others ask', () {
    const host = PhoneDocsHost();
    expect(host.international('+1 (212) 555-0101'), '+12125550101');
    expect(host.international('2125550101'), isNull);
  });

  test('uses the production servers unless told otherwise', () {
    final store = docsStore('Basic me') as HttpDocsStore;
    expect('${store.mail}', 'https://jmap.numberinbox.com');
    expect('${store.documents}', 'https://office.numberinbox.com');
    expect(store.login, 'Basic me');
  });
}
