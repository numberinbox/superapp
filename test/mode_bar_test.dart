import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/mode_bar.dart';

ThemeData theme(Brightness brightness) => ThemeData(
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
          bottomNavigationBar: ModeBar(
            theme: theme(brightness),
            selectedIndex: index,
            onSelected: selected.add,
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

  testWidgets('has no line, shadow or pill', (tester) async {
    await pump(tester);
    expect(surface(tester).elevation, 0);
    expect(inBar(find.byType(DecoratedBox)), findsNothing);
    expect(inBar(find.byType(Divider)), findsNothing);
  });

  testWidgets('only the colour shows which side is selected', (tester) async {
    Color iconColor(IconData icon) =>
        tester.widget<Icon>(inBar(find.byIcon(icon))).color!;
    Color textColor(String text) =>
        tester.widget<Text>(inBar(find.text(text))).style!.color!;

    await pump(tester, index: 1);
    final scheme = theme(Brightness.light).colorScheme;
    expect(iconColor(Icons.chat_bubble_outline), scheme.primary);
    expect(textColor('Chat'), scheme.primary);
    expect(iconColor(Icons.mail_outline), scheme.onSurfaceVariant);
    expect(textColor('Mail'), scheme.onSurfaceVariant);
  });

  testWidgets('the icon sits beside the label', (tester) async {
    await pump(tester);
    final icon = tester.getCenter(find.byIcon(Icons.mail_outline));
    final label = tester.getCenter(find.text('Mail'));
    expect(icon.dy, moreOrLessEquals(label.dy, epsilon: 2));
    expect(icon.dx, lessThan(label.dx));
  });

  testWidgets('a tap anywhere in a half selects it', (tester) async {
    await pump(tester);
    final area = tester.getRect(bar);
    await tester.tapAt(area.topRight + const Offset(-2, 2));
    await tester.tapAt(area.bottomLeft + const Offset(2, -2));
    expect(selected, [1, 0]);
  });

  testWidgets('screen readers hear two tabs, one selected', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final mail = tester.getSemantics(find.bySemanticsLabel('Mail\nTab 1 of 2'));
    expect(
      mail,
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(mail.rect.height, 48);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Chat\nTab 2 of 2')),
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
