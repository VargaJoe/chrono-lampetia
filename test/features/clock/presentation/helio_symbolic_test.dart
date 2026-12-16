// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';

import '../../../helpers/m2_test_harness.dart';

Future<ui.Image> _hands(DateTime time) async {
  final recorder = ui.PictureRecorder();
  ClockPainter(
    time: time,
    theme: ThemeService.getClockTheme(AppSkin.helio, Brightness.light),
    handStyle: 'sculpted',
    clockFace: 'handsOnly',
    showSecondsHand: false,
  ).paint(Canvas(recorder), const Size(200, 200));
  final picture = recorder.endRecording();
  final image = await picture.toImage(200, 200);
  picture.dispose();
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });

  test(
    'solar crown is a removable layer with genuinely clear center and edges',
    () async {
      final config = ThemeService.getSkinConfiguration(AppSkin.helio);
      expect(config.defaultClockFace, 'framedQuarterTicks');
      expect(config.effects!.handStyle, 'sculpted');
      expect(config.effects!.outlinedReadouts, isFalse);
      expect(config.effects!.offsetBadge, isTrue);
      final image = await loadImage(config.components!.bezelImage!);
      expect(image, isNotNull);
      try {
        final rgba = await image!.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        final data = rgba!.buffer.asUint8List();
        int alpha(int x, int y) => data[(y * image.width + x) * 4 + 3];
        final center = Offset(image.width / 2, image.height / 2);
        final clearRadius = image.width * .34;
        var materialPixels = 0;
        var maxInteriorAlpha = 0;
        var maxEdgeAlpha = 0;
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            final a = alpha(x, y);
            if ((Offset(x.toDouble(), y.toDouble()) - center).distance <
                clearRadius) {
              if (a > maxInteriorAlpha) maxInteriorAlpha = a;
            }
            if (x == 0 ||
                y == 0 ||
                x == image.width - 1 ||
                y == image.height - 1) {
              if (a > maxEdgeAlpha) maxEdgeAlpha = a;
            }
            if (a > 200) materialPixels++;
          }
        }
        expect(
          maxInteriorAlpha,
          lessThanOrEqualTo(2),
          reason: 'No baked hands, indices or sky',
        );
        expect(
          maxEdgeAlpha,
          lessThanOrEqualTo(2),
          reason: 'Corona must not crop at canvas edge',
        );
        expect(materialPixels, greaterThan(image.width * image.height * .08));
        expect(materialPixels, lessThan(image.width * image.height * .30));
      } finally {
        image?.dispose();
      }
    },
  );

  test(
    'sculpted hour hand rotates around the same hub and the minute hand stays at twelve',
    () async {
      Future<int> visible(DateTime time, Rect area) async {
        final image = await _hands(time);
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

      final three = DateTime.utc(2026, 6, 21, 3);
      final nine = DateTime.utc(2026, 6, 21, 9);
      const right = Rect.fromLTRB(120, 94, 153, 106);
      const left = Rect.fromLTRB(47, 94, 80, 106);
      const top = Rect.fromLTRB(95, 25, 105, 70);
      expect(await visible(three, right), greaterThan(50));
      expect(await visible(three, left), 0);
      expect(await visible(nine, left), greaterThan(50));
      expect(await visible(nine, right), 0);
      expect(await visible(three, top), await visible(nine, top));
    },
  );
}
