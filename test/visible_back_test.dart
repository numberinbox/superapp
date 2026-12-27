import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/visible_back.dart';

/// A minimal router app: one page, and a second one once [push] is called.
class _Pages extends RouterDelegate<Object>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Object> {
  @override
  final navigatorKey = GlobalKey<NavigatorState>();
  bool _second = false;

  void push() {
    _second = true;
    notifyListeners();
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [
      const MaterialPage<void>(child: Text('first')),
      if (_second) const MaterialPage<void>(child: Text('second')),
    ],
    onDidRemovePage: (_) => _second = false,
  );

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}

/// A router app that answers back itself, with no navigator.
class _OwnBack extends RouterDelegate<Object> with ChangeNotifier {
  int asked = 0;

  @override
  Widget build(BuildContext context) => const Text('own');

  @override
  Future<bool> popRoute() async {
    asked++;
    return true;
  }

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}

void main() {
  final root = GlobalKey();

  Future<void> pump(WidgetTester tester, Widget app) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(key: root, child: app),
    ),
  );

  Future<bool> back(WidgetTester tester) async {
    final handled = goBackIn(root.currentContext!);
    await tester.pumpAndSettle();
    return handled;
  }

  testWidgets('closes the page of a navigator app, then reports nothing left', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await pump(
      tester,
      MaterialApp(navigatorKey: navigator, home: const Text('home')),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('page')),
    );
    await tester.pumpAndSettle();
    expect(await back(tester), isTrue);
    expect(find.text('home'), findsOneWidget);
    expect(await back(tester), isFalse);
  });

  testWidgets('closes the page of a router app, then reports nothing left', (
    tester,
  ) async {
    final pages = _Pages();
    addTearDown(pages.dispose);
    await pump(
      tester,
      MaterialApp.router(
        routerDelegate: pages,
        backButtonDispatcher: RootBackButtonDispatcher(),
      ),
    );
    pages.push();
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    expect(await back(tester), isTrue);
    expect(find.text('first'), findsOneWidget);
    expect(await back(tester), isFalse);
  });

  // Chat's app lock wraps its router in a navigator of its own.
  testWidgets('a navigator around a router app does not take back from it', (
    tester,
  ) async {
    final pages = _Pages();
    addTearDown(pages.dispose);
    await pump(
      tester,
      MaterialApp.router(
        routerDelegate: pages,
        backButtonDispatcher: RootBackButtonDispatcher(),
        builder: (_, child) => Navigator(
          pages: [MaterialPage<void>(child: child!)],
          onDidRemovePage: (_) {},
        ),
      ),
    );
    pages.push();
    await tester.pumpAndSettle();
    expect(await back(tester), isTrue);
    expect(find.text('first'), findsOneWidget);
    expect(await back(tester), isFalse);
  });

  testWidgets('closes an open dialog before the page below it', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await pump(
      tester,
      MaterialApp(navigatorKey: navigator, home: const Text('home')),
    );
    showDialog<void>(
      context: navigator.currentContext!,
      builder: (_) => const Dialog(child: Text('dialog')),
    );
    await tester.pumpAndSettle();
    expect(await back(tester), isTrue);
    expect(find.text('dialog'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a page that blocks back stays, and the app is not left', (
    tester,
  ) async {
    var asked = 0;
    await pump(
      tester,
      MaterialApp(
        home: PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, _) => asked++,
          child: const Text('unsaved'),
        ),
      ),
    );
    expect(await back(tester), isTrue);
    expect(asked, 1);
    expect(find.text('unsaved'), findsOneWidget);
  });

  testWidgets('with no app below there is nothing to go back in', (
    tester,
  ) async {
    await pump(tester, const Text('loading'));
    expect(await back(tester), isFalse);
  });

  testWidgets('an app next to it is not asked', (tester) async {
    final other = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            MaterialApp(navigatorKey: other, home: const Text('other home')),
            SizedBox(
              key: root,
              child: const MaterialApp(home: Text('mine')),
            ),
          ],
        ),
      ),
    );
    other.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('other page')),
    );
    await tester.pumpAndSettle();
    expect(await back(tester), isFalse);
    expect(other.currentState!.canPop(), isTrue);
  });

  testWidgets('a router app decides what back does itself', (tester) async {
    final delegate = _OwnBack();
    addTearDown(delegate.dispose);
    await pump(
      tester,
      MaterialApp.router(
        routerDelegate: delegate,
        backButtonDispatcher: RootBackButtonDispatcher(),
      ),
    );
    expect(await back(tester), isTrue);
    expect(delegate.asked, 1);
  });

  testWidgets('only the first app found below is asked', (tester) async {
    final first = GlobalKey<NavigatorState>();
    final second = GlobalKey<NavigatorState>();
    await pump(
      tester,
      Stack(
        children: [
          MaterialApp(navigatorKey: first, home: const Text('a')),
          MaterialApp(navigatorKey: second, home: const Text('b')),
        ],
      ),
    );
    for (final navigator in [first, second]) {
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Text('page')),
      );
    }
    await tester.pumpAndSettle();
    expect(await back(tester), isTrue);
    expect(first.currentState!.canPop(), isFalse);
    expect(second.currentState!.canPop(), isTrue);
  });
}
