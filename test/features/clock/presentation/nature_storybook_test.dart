// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/clock_readability.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';

import '../../../helpers/m2_home_fixture.dart';
import '../../../helpers/m2_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'Nature map actions contrast with their filled buttons $brightness',
      (tester) async {
        await pumpM2Home(
          tester,
          skin: AppSkin.natureRetreat,
          brightness: brightness,
          loading: true,
          preferences: m2Preferences(readabilityPanels: false),
        );
        final actions = find.byKey(const ValueKey('location-actions'));
        final buttons =
            tester
                .widgetList<HelioGlassFab>(
                  find.descendant(
                    of: actions,
                    matching: find.byType(HelioGlassFab),
                  ),
                )
                .toList();
        expect(buttons, hasLength(2));
        for (final button in buttons) {
          final paintedFill = Color.alphaBlend(
            button.fill,
            const Color(0xFFCBD3C6),
          );
          expect(
            ClockReadability.contrast(button.iconColor, paintedFill),
            greaterThanOrEqualTo(4.5),
            reason: button.tooltip,
          );
        }
        final spinner = tester.widget<CircularProgressIndicator>(
          find.descendant(
            of: actions,
            matching: find.byType(CircularProgressIndicator),
          ),
        );
        expect(spinner.color, buttons.last.iconColor);
        await tester.pumpWidget(const SizedBox.shrink());
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );
  }

  test(
    'ivy is a clear removable layer with no baked clock in its center',
    () async {
      final config = ThemeService.getSkinConfiguration(AppSkin.natureRetreat);
      expect(config.effects!.handStyle, 'botanical');
      expect(config.effects!.outlinedReadouts, isFalse);
      expect(config.components!.hasHandImages, isFalse);
      final image = (await loadImage(config.components!.bezelImage!))!;
      try {
        final data =
            (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
        final center = Offset(image.width / 2, image.height / 2);
        var interiorAlpha = 0;
        var edgeAlpha = 0;
        var material = 0;
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            final a = data[(y * image.width + x) * 4 + 3];
            if ((Offset(x.toDouble(), y.toDouble()) - center).distance <
                    image.width * .25 &&
                a > interiorAlpha) {
              interiorAlpha = a;
            }
            if ((x == 0 ||
                    y == 0 ||
                    x == image.width - 1 ||
                    y == image.height - 1) &&
                a > edgeAlpha) {
              edgeAlpha = a;
            }
            if (a > 200) material++;
          }
        }
        expect(interiorAlpha, lessThanOrEqualTo(2));
        expect(edgeAlpha, lessThanOrEqualTo(2));
        expect(
          material / (image.width * image.height),
          inExclusiveRange(.05, .18),
        );
      } finally {
        image.dispose();
      }
    },
  );

  test(
    'wooden hour leaf moves about the hub while minute hand stays at twelve',
    () async {
      Future<int> visible(int hour, Rect area) async {
        final recorder = ui.PictureRecorder();
        ClockPainter(
          time: DateTime.utc(2026, 6, 21, hour),
          theme: ThemeService.getClockTheme(
            AppSkin.natureRetreat,
            Brightness.light,
          ),
          handStyle: 'botanical',
          clockFace: 'handsOnly',
          showSecondsHand: false,
        ).paint(Canvas(recorder), const Size(200, 200));
        final picture = recorder.endRecording();
        final image = await picture.toImage(200, 200);
        picture.dispose();
        final data =
            (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
        image.dispose();
        var count = 0;
        for (var y = area.top.toInt(); y < area.bottom; y++) {
          for (var x = area.left.toInt(); x < area.right; x++) {
            if (data[(y * 200 + x) * 4 + 3] > 180) count++;
          }
        }
        return count;
      }

      const right = Rect.fromLTRB(120, 94, 155, 106);
      const left = Rect.fromLTRB(45, 94, 80, 106);
      const top = Rect.fromLTRB(95, 25, 105, 70);
      expect(await visible(3, right), greaterThan(50));
      expect(await visible(3, left), 0);
      expect(await visible(9, left), greaterThan(50));
      expect(await visible(9, right), 0);
      expect(await visible(3, top), await visible(9, top));
    },
  );
}
