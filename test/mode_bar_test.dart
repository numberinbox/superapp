import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/mode_bar.dart';

ThemeData theme(Brightness brightness) => ThemeData(
  fontFamily: 'TabProofInter',
  brightness: brightness,
  scaffoldBackgroundColor: brightness == Brightness.light
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF101010),
  colorScheme:
      ColorScheme.fromSeed(
        seedColor: Colors.teal,
        brightness: brightness,
      ).copyWith(
        primary: const Color(0xFF0B7A94),
        onSurfaceVariant: const Color(0xFF6B7280),
      ),
);

void main() {
  setUpAll(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    const fontDirectory = 'packages/linagora_design_flutter/assets/fonts';
    await (FontLoader('TabProofInter')
          ..addFont(rootBundle.load('$fontDirectory/TwakeInter-Medium.ttf'))
          ..addFont(rootBundle.load('$fontDirectory/TwakeInter-Bold.ttf')))
        .load();
  });

  final selected = <int>[];
  setUp(selected.clear);

  Future<void> pump(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
    int index = 0,
    double inset = 0,
    double textScale = 1,
    double width = 400,
    TextDirection direction = TextDirection.ltr,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: EdgeInsets.only(bottom: inset),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Directionality(textDirection: direction, child: child!),
        ),
        home: Scaffold(
          bottomNavigationBar: RepaintBoundary(
            key: const Key('mode_bar_appearance'),
            child: ModeBar(
              theme: theme(brightness),
              selectedIndex: index,
              onSelected: selected.add,
            ),
          ),
        ),
      ),
    );
  }

  final bar = find.byType(ModeBar);
  Finder inBar(Finder finder) => find.descendant(of: bar, matching: finder);
  Material surface(WidgetTester tester) =>
      tester.widgetList<Material>(inBar(find.byType(Material))).single;

  testWidgets('is 48 high, plus the phone\'s bottom inset', (tester) async {
    await pump(tester);
    expect(tester.getSize(bar).height, 48);
    await pump(tester, inset: 24);
    expect(tester.getSize(bar).height, 72);
  });

  for (final brightness in Brightness.values) {
    testWidgets('has the page colour, ${brightness.name}', (tester) async {
      await pump(tester, brightness: brightness);
      expect(surface(tester).color, theme(brightness).scaffoldBackgroundColor);
    });
  }

  testWidgets('has no line or bar shadow and shows one selected highlight', (
    tester,
  ) async {
    await pump(tester);
    expect(surface(tester).elevation, 0);
    expect(inBar(find.byType(Divider)), findsNothing);
    expect(inBar(find.byType(DecoratedBox)), findsOneWidget);
  });

  for (final (brightness, index, accent, tint) in const [
    (Brightness.light, 0, Color(0xFF0B7A94), Color(0xFFEDF9FB)),
    (Brightness.light, 1, Color(0xFF932878), Color(0xFFFCE5F5)),
    (Brightness.dark, 1, Color(0xFFFF9FDA), Color(0xFF522240)),
    (Brightness.light, 2, Color(0xFFA4570A), Color(0xFFFFF3DA)),
    (Brightness.dark, 2, Color(0xFFFFC369), Color(0xFF4C2F09)),
    (Brightness.light, 3, Color(0xFF3B5BDB), Color(0xFFE7ECFF)),
    (Brightness.dark, 3, Color(0xFFA9BCFF), Color(0xFF26335F)),
  ]) {
    testWidgets('the selected accent belongs to tab $index in $brightness', (
      tester,
    ) async {
      await pump(tester, brightness: brightness, index: index);
      const icons = [
        Icons.mail_outline,
        Icons.chat_bubble_outline,
        Icons.calendar_today_outlined,
        Icons.description_outlined,
      ];
      final highlight = inBar(find.byType(DecoratedBox));
      expect(highlight, findsOneWidget);
      final decoration = tester.widget<DecoratedBox>(highlight).decoration;
      expect(
        decoration,
        isA<BoxDecoration>().having((box) => box.color, 'fill', tint),
      );
      expect(
        find.descendant(of: highlight, matching: find.byIcon(icons[index])),
        findsOneWidget,
      );
      for (final (tab, icon) in icons.indexed) {
        expect(
          tester.widget<Icon>(inBar(find.byIcon(icon))).color,
          tab == index
              ? accent
              : theme(brightness).colorScheme.onSurfaceVariant,
        );
      }
    });
  }

  testWidgets('each tab shows its own selected appearance', (tester) async {
    final bar = find.byKey(const Key('mode_bar_appearance'));
    await pump(tester, index: 0);
    await expectLater(bar, matchesGoldenFile('goldens/mode_bar_mail.png'));
    await pump(tester, index: 1);
    await expectLater(bar, matchesGoldenFile('goldens/mode_bar_chat.png'));
    await pump(tester, index: 2);
    await expectLater(bar, matchesGoldenFile('goldens/mode_bar_calendar.png'));
    await pump(tester, index: 3);
    await expectLater(bar, matchesGoldenFile('goldens/mode_bar_docs.png'));
    // Drawn on a Mac: Linux smooths text differently.
  }, skip: !Platform.isMacOS);

  testWidgets('shows icons only', (tester) async {
    await pump(tester);
    expect(inBar(find.byType(Icon)), findsNWidgets(4));
    expect(inBar(find.byType(Text)), findsNothing);
  });

  testWidgets('a long press shows the name above the bar', (tester) async {
    // Like the app, which has no overlay above the bar.
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, _) => Align(
          alignment: Alignment.bottomCenter,
          child: ModeBar(
            theme: ThemeData(),
            selectedIndex: 0,
            onSelected: (tab) => selected.add(tab),
          ),
        ),
      ),
    );
    await tester.longPress(find.byIcon(Icons.description_outlined));
    await tester.pump(const Duration(milliseconds: 300));
    final name = tester.getRect(find.text('Docs'));
    expect(name.bottom, lessThanOrEqualTo(tester.getRect(bar).top));
    expect(name.right, lessThanOrEqualTo(800));
    expect(selected, isEmpty);
  });

  testWidgets('a tap anywhere in a quarter selects it', (tester) async {
    await pump(tester);
    final area = tester.getRect(bar);
    await tester.tapAt(area.topRight + const Offset(-2, 2));
    await tester.tapAt(area.bottomLeft + const Offset(2, -2));
    await tester.tapAt(area.topLeft + const Offset(102, 2));
    expect(selected, [3, 0, 1]);
  });

  testWidgets('screen readers hear four tabs, one selected', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final mail = tester.getSemantics(find.bySemanticsLabel('Mail\nTab 1 of 4'));
    expect(
      mail,
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(mail.rect.height, 48);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Chat\nTab 2 of 4')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Calendar\nTab 3 of 4')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Docs\nTab 4 of 4')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('the largest text fits a narrow phone', (tester) async {
    await pump(tester, textScale: 3.5, width: 320);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(bar).height, 48);
  });

  testWidgets('right-to-left puts Mail on the right', (tester) async {
    await pump(tester, direction: TextDirection.rtl);
    expect(
      tester.getCenter(find.byIcon(Icons.mail_outline)).dx,
      greaterThan(tester.getCenter(find.byIcon(Icons.chat_bubble_outline)).dx),
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets('the phone buttons match, ${brightness.name}', (tester) async {
      await pump(tester, brightness: brightness);
      final style = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            inBar(find.byType(AnnotatedRegion<SystemUiOverlayStyle>)),
          )
          .value;
      expect(
        style.systemNavigationBarColor,
        theme(brightness).scaffoldBackgroundColor,
      );
      expect(
        style.systemNavigationBarIconBrightness,
        brightness == Brightness.light ? Brightness.dark : Brightness.light,
      );
    });
  }
}
