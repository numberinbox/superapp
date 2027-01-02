import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberinbox_docs/numberinbox_docs.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superapp/docs_host.dart';
import 'package:superapp/people_names.dart';

const _dana = Person(name: 'Dana', number: '+1 212 555 0133');
const _alex = Person(name: 'Alex', number: '212 555 0134');

void _answerPermissions(Future<Object?> Function(MethodCall)? answer) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/permissions/methods'),
          answer,
        );

void main() {
  late List<Person> contacts;
  final permissionCalls = <String>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contacts = [_dana, _alex];
    TestWidgetsFlutterBinding.ensureInitialized();
    permissionCalls.clear();
    _answerPermissions((call) async {
      permissionCalls.add(call.method);
      // Denied.
      return call.method == 'checkPermissionStatus' ? 0 : <int, int>{2: 0};
    });
  });
  tearDown(() => _answerPermissions(null));

  Future<PeopleNames> names() async {
    final names = PeopleNames(saved: () async => contacts);
    await names.load();
    return names;
  }

  test('a contact saved with a country is found by number', () async {
    expect((await names()).nameOf('+12125550133'), 'Dana');
  });

  test('a chosen country names a contact saved without one', () async {
    final people = await names();
    await people.choose('212 555 0134', '+12125550134');
    expect(people.nameOf('+12125550134'), 'Alex');
  });

  test('the choice is still known after a restart', () async {
    await (await names()).choose('212 555 0134', '+12125550134');
    expect((await names()).nameOf('+12125550134'), 'Alex');
  });

  test('spaces and punctuation in the saved number do not matter', () async {
    await (await names()).choose('212 555 0134', '+12125550134');
    contacts = [const Person(name: 'Alex', number: '(212) 555-0134')];
    expect((await names()).nameOf('+12125550134'), 'Alex');
  });

  test('a later choice replaces the earlier one', () async {
    final people = await names();
    await people.choose('212 555 0134', '+12125550134');
    await people.choose('212 555 0134', '+662125550134');
    expect(people.nameOf('+662125550134'), 'Alex');
    expect(people.nameOf('+12125550134'), isNull);
  });

  test(
    'without a choice there is no name, and no name is ever stored',
    () async {
      final people = await names();
      expect(people.nameOf('+12125550134'), isNull);
      await people.choose('212 555 0134', '+12125550134');
      final preferences = await SharedPreferences.getInstance();
      for (final key in preferences.getKeys()) {
        expect('${preferences.get(key)}', isNot(contains('Alex')));
      }
    },
  );

  testWidgets('a renamed or deleted contact follows on return to the app', (
    tester,
  ) async {
    final people = await names();
    people.follow();
    addTearDown(people.dispose);
    var changes = 0;
    people.addListener(() => changes++);
    Future<void> comeBack() async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    contacts = [const Person(name: 'Dana R', number: '+1 212 555 0133')];
    await comeBack();
    expect(people.nameOf('+12125550133'), 'Dana R');
    expect(changes, 1);
    await comeBack();
    expect(changes, 1, reason: 'nothing changed');
    contacts = [];
    await comeBack();
    expect(people.nameOf('+12125550133'), isNull);
  });

  test('gives every name it has, read afresh', () async {
    final people = await names();
    contacts = [_dana];
    expect(await people.names(), {'+12125550133': 'Dana'});
  });

  test('without permission there are no names and nobody is asked', () async {
    expect(await allowedContacts(), isEmpty);
    expect(permissionCalls, ['checkPermissionStatus']);
  });

  Future<Future<String?>> askCountry(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final chosen = const PhoneDocsHost().withCountry(
      tester.element(find.byType(Scaffold)),
      '212 555 0134',
      name: 'Alex',
    );
    await tester.pumpAndSettle();
    return chosen;
  }

  testWidgets('the country sheet says whose number it is', (tester) async {
    await askCountry(tester);
    expect(find.textContaining('Alex'), findsOneWidget);
  });

  testWidgets('a chosen country is remembered', (tester) async {
    final chosen = await askCountry(tester);
    await tester.enterText(find.byType(TextField), 'United States');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'United States').first);
    await tester.pumpAndSettle();
    expect(await chosen, '+12125550134');
    expect((await names()).nameOf('+12125550134'), 'Alex');
  });

  testWidgets('closing the country sheet stores nothing', (tester) async {
    final chosen = await askCountry(tester);
    Navigator.of(tester.element(find.byType(TextField))).pop();
    await tester.pumpAndSettle();
    expect(await chosen, isNull);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('a slow earlier read does not undo a later one', () async {
    final first = Completer<List<Person>>();
    var reads = 0;
    final people = PeopleNames(
      saved: () => reads++ == 0 ? first.future : Future.value(contacts),
    );
    final slow = people.load();
    await people.load();
    first.complete(const []);
    await slow;
    expect(people.nameOf('+12125550133'), 'Dana');
  });
}
