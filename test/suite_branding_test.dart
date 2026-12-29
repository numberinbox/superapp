import 'dart:io';

import 'package:core/presentation/resources/numberinbox_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/suite_brand.dart';
import 'package:tmail_ui_user/features/numberinbox/entry_branding.dart';
import 'package:tmail_ui_user/features/starting_page/presentation/twake_welcome/widgets/branded_action_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('the suite owns its launcher and splash assets on iOS', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    expect(project, contains('path = Runner/Assets.xcassets;'));
    expect(
      project,
      contains('path = Runner/Base.lproj/LaunchScreen.storyboard;'),
    );
    expect(
      File('ios/Runner/Assets.xcassets/AppIcon.appiconset/1024.png')
          .existsSync(),
      isTrue,
    );
  });

  test('the shared sign-in assets are bundled by the suite', () {
    expect(File('assets/suite_brand/splash_mark.png').existsSync(), isTrue);
    expect(File('assets/suite_brand/wordmark.svg').existsSync(), isTrue);
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/suite_brand/'),
    );
  });

  test('the suite button maintains white-text contrast', () {
    final shader = SuiteBrand.actionGradient;
    for (var i = 0; i <= 100; i++) {
      final stopPosition = i * (shader.colors.length - 1) / 100;
      final lower = stopPosition.floor();
      final upper = stopPosition.ceil();
      final sample = Color.lerp(
        shader.colors[lower],
        shader.colors[upper],
        stopPosition - lower,
      )!;
      expect(
        1.05 / (sample.computeLuminance() + 0.05),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('the Flutter bundle serves the approved assets', () async {
    expect(
      (await rootBundle.load(SuiteBrand.markAsset)).lengthInBytes,
      greaterThan(0),
    );
    expect(
      await rootBundle.loadString(SuiteBrand.wordmarkAsset),
      contains('#E6A704'),
    );
  });

  testWidgets('only the hosted entry actions use the suite gradient', (
    tester,
  ) async {
    for (final label in ['Send code', 'Verify']) {
      final button = BrandedActionButton(label: label, onPressed: () {});
      await tester.pumpWidget(MaterialApp(home: button));
      final fill = find.descendant(
        of: find.byType(BrandedActionButton),
        matching: find.byType(DecoratedBox),
      );
      expect(
        (tester.widget<DecoratedBox>(fill.first).decoration as BoxDecoration)
            .gradient,
        NumberInboxPalette.primaryActionGradient,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: EntryBranding(
            markAsset: SuiteBrand.markAsset,
            wordmarkAsset: SuiteBrand.wordmarkAsset,
            actionGradient: SuiteBrand.actionGradient,
            child: button,
          ),
        ),
      );
      expect(
        (tester.widget<DecoratedBox>(fill.first).decoration as BoxDecoration)
            .gradient,
        SuiteBrand.actionGradient,
      );
    }
  });
}
