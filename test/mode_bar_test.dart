import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
  ]) {
    testWidgets('the selected accent belongs to tab $index in $brightness', (
      tester,
    ) async {
      await pump(tester, brightness: brightness, index: index);
      final selectedLabel = ['Mail', 'Chat', 'Calendar'][index];
      final inactiveLabel = index == 0 ? 'Chat' : 'Mail';
      final selectedIcon = [
        Icons.mail_outline,
        Icons.chat_bubble_outline,
        Icons.calendar_today_outlined,
      ][index];
      final highlight = inBar(find.byType(DecoratedBox));
      expect(highlight, findsOneWidget);
      final decoration = tester.widget<DecoratedBox>(highlight).decoration;
      expect(
        decoration,
        isA<BoxDecoration>().having((box) => box.color, 'fill', tint),
      );
      expect(
        find.descendant(of: highlight, matching: find.text(selectedLabel)),
        findsOneWidget,
      );
      expect(
        tester.widget<Icon>(inBar(find.byIcon(selectedIcon))).color,
        accent,
      );
      final selectedStyle = tester
          .widget<Text>(inBar(find.text(selectedLabel)))
          .style!;
      final inactiveStyle = tester
          .widget<Text>(inBar(find.text(inactiveLabel)))
          .style!;
      expect(selectedStyle.color, accent);
      expect(selectedStyle.fontWeight, FontWeight.w700);
      expect(
        inactiveStyle.color,
        theme(brightness).colorScheme.onSurfaceVariant,
      );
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
    // Drawn on a Mac: Linux smooths text differently.
  }, skip: !Platform.isMacOS);

  testWidgets('the icon sits beside the label', (tester) async {
    await pump(tester);
    final icon = tester.getCenter(find.byIcon(Icons.mail_outline));
    final label = tester.getCenter(find.text('Mail'));
    expect(icon.dy, moreOrLessEquals(label.dy, epsilon: 2));
    expect(icon.dx, lessThan(label.dx));
  });

  testWidgets('a tap anywhere in a third selects it', (tester) async {
    await pump(tester);
    final area = tester.getRect(bar);
    await tester.tapAt(area.topRight + const Offset(-2, 2));
    await tester.tapAt(area.bottomLeft + const Offset(2, -2));
    expect(selected, [2, 0]);
  });

  testWidgets('screen readers hear three tabs, one selected', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final mail = tester.getSemantics(find.bySemanticsLabel('Mail\nTab 1 of 3'));
    expect(
      mail,
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(mail.rect.height, 48);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Chat\nTab 2 of 3')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Calendar\nTab 3 of 3')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('the largest text fits a narrow phone', (tester) async {
    await pump(tester, textScale: 3.5, width: 320);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(bar).height, 48);
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('no label is cut off, ${width.toInt()} wide', (tester) async {
      for (var index = 0; index < 3; index++) {
        await pump(tester, textScale: 3.5, width: width, index: index);
        for (final (tab, label) in ['Mail', 'Chat', 'Calendar'].indexed) {
          final text = inBar(find.text(label));
          expect(
            tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
            isFalse,
            reason: '$label with tab $index selected',
          );
          final drawn = tester.getRect(text);
          expect(drawn.left, greaterThanOrEqualTo(width / 3 * tab));
          expect(drawn.right, lessThanOrEqualTo(width / 3 * (tab + 1)));
        }
        expect(tester.getSize(bar).height, 48);
      }
    });
  }

  testWidgets('right-to-left puts Mail on the right', (tester) async {
    await pump(tester, direction: TextDirection.rtl);
    expect(
      tester.getCenter(find.text('Mail')).dx,
      greaterThan(tester.getCenter(find.text('Chat')).dx),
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
