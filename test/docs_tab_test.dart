import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberinbox_docs/numberinbox_docs.dart';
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

  test('uses the production servers unless told otherwise', () {
    final store = docsStore('Basic me') as HttpDocsStore;
    expect('${store.mail}', 'https://jmap.numberinbox.com');
    expect('${store.documents}', 'https://office.numberinbox.com');
    expect(store.login, 'Basic me');
  });
}
