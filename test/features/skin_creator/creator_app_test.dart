// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/skin_creator_main.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_validator.dart';
import 'package:solar_time/src/features/skin_creator/presentation/creator_app.dart';

Future<void> ready(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  test('Creator honours explicit and domain language', () {
    expect(
      creatorLanguage(Uri.parse('https://lampetia.vargajoe.hu/create/')),
      'hu',
    );
    expect(
      creatorLanguage(
        Uri.parse('https://lampetia.vargajoe.hu/create/?lang=en'),
      ),
      'en',
    );
    expect(
      creatorLanguage(Uri.parse('http://localhost/create/?lang=hu')),
      'hu',
    );
    expect(
      creatorLanguage(
        Uri.parse('https://lampetia.vargajoe.eu/create/?lang=bad'),
      ),
      'en',
    );
  });

  for (final size in [const Size(320, 568), const Size(1280, 900)]) {
    testWidgets('Editor and fixed preview fit $size with large text', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const CreatorApp(initialLanguage: 'hu'));
      await ready(tester);
      expect(find.text('Skinkészítő'), findsOneWidget);
      expect(find.byTooltip('Forráskód'), findsOneWidget);
      expect(find.text('Alkosd meg a sajátodat.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (size.width < 1050) {
        for (var step = 0; step < 4; step++) {
          await tester.tap(find.text('Tovább'));
          await ready(tester);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Guided step ${step + 2}',
          );
        }
        await tester.scrollUntilVisible(
          find.text('.solar-skin letöltése'),
          160,
          scrollable:
              find
                  .descendant(
                    of: find.byKey(const ValueKey('editor-4')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
        );
        expect(find.text('.solar-skin letöltése'), findsOneWidget);
      }
      if (size.width < 1050) {
        await tester.tap(find.text('Előnézet'));
        await ready(tester);
      }
      expect(find.text('Megjelenési előnézet'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Guided edit emits a native-valid resumable package', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Uint8List? exported;
    String? filename;
    await tester.pumpWidget(
      CreatorApp(
        onDownload: (bytes, name) {
          exported = bytes;
          filename = name;
        },
      ),
    );
    await ready(tester);
    await tester.tap(find.text('3. Style'));
    await tester.pump();
    final weight = find.widgetWithText(
      DropdownButtonFormField<String>,
      'Heading weight',
    );
    await tester.ensureVisible(weight);
    await tester.tap(weight);
    await tester.pumpAndSettle();
    await tester.tap(find.text('500').last);
    await ready(tester);
    await tester.tap(find.text('4. Details'));
    await tester.pump();
    final name = find.widgetWithText(TextFormField, 'Skin name');
    await tester.enterText(name, 'First Test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Author'), 'Alex');
    await ready(tester);
    expect(find.widgetWithText(TextFormField, 'Package ID'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is SelectableText && w.data == 'community.first-test-alex',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('5. Save'));
    await tester.pump();
    await tester.tap(find.text('Download .solar-skin'));
    await ready(tester);
    expect(exported, isNotNull);
    expect(filename, endsWith('.solar-skin'));
    final validated = await tester.runAsync(
      () => SkinPackageValidator.validate(exported!),
    );
    expect(validated!.name, 'First Test');
    expect(validated.id, 'community.first-test-alex');
    expect(filename, 'community.first-test-alex.solar-skin');
    expect(validated.config.typography.headingWeight, 500);
    expect(find.textContaining('Download started.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Invalid details block export and retain last good preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var downloads = 0;
    await tester.pumpWidget(CreatorApp(onDownload: (_, _) => downloads++));
    await ready(tester);
    await tester.tap(find.text('4. Details'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Version'),
      'invalid-version',
    );
    await ready(tester);
    await tester.tap(find.text('5. Save'));
    await tester.pump();
    await tester.tap(find.text('Download .solar-skin'));
    await ready(tester);
    expect(downloads, 0);
    expect(find.textContaining('Please check your project:'), findsOneWidget);
    expect(
      find.textContaining('Showing the last valid preview.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
