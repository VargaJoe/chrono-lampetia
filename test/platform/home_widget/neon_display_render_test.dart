// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

Future<Uint8List> _rgba(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final result = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return result!.buffer.asUint8List();
}

Future<Uint8List> _render({
  Size size = const Size(140, 140),
  SkinEffects? effects,
  String? family,
  bool beside = false,
  bool transparent = true,
  WidgetDigital2x2Layout layout = WidgetDigital2x2Layout.inline,
  DateTime? time,
}) => const WidgetBitmapRenderer().renderPng(
  logicalSize: size,
  solarTime: time ?? DateTime.utc(2026, 11, 6, 22, 10),
  offset: const Duration(minutes: -34),
  clockTheme: ThemeService.getClockTheme(AppSkin.cyberpunk, Brightness.dark),
  atmosphereStills: null,
  bezelImagePath: null,
  showAtmosphere: true,
  transparentBackground: transparent,
  showDigital: true,
  showHands: false,
  digitalInBezel: !beside,
  digitalLayout: layout,
  clockFace: 'handsOnly',
  effects: effects,
  displayFontFamily: family,
  fontFamily: 'Figtree',
  displayFontWeight: 400,
  pixelRatio: 1,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ThemeService.loadJsonSkins);

  test(
    'isolate loads the actual display asset before measuring or drawing',
    () async {
      // Deliberately do not call the M2 font harness here. The production renderer
      // must load its own source TTF, as it does in the launcher isolate.
      const effects = SkinEffects(neonDisplay: true, outlinedReadouts: false);
      final actual = await _render(effects: effects);
      expect(actual, await _render(effects: effects, family: 'ChronoNeon'));
      expect(actual, isNot(await _render(effects: effects, family: 'Figtree')));
      expect(
        actual,
        isNot(
          await _render(
            effects: effects,
            time: DateTime.utc(2026, 11, 6, 12, 34),
          ),
        ),
      );
    },
  );

  for (final layout in WidgetDigital2x2Layout.values) {
    test('small clear $layout keeps neon ink and a dual silhouette', () async {
      final image = await _rgba(
        await _render(
          layout: layout,
          size: const Size(100, 100),
          effects: const SkinEffects(
            neonDisplay: true,
            outlinedReadouts: false,
          ),
        ),
      );
      var clear = 0, cyan = 0, dark = 0, magenta = 0;
      for (var i = 0; i < image.length; i += 4) {
        final r = image[i],
            g = image[i + 1],
            b = image[i + 2],
            a = image[i + 3];
        if (a == 0) clear++;
        if (a > 150 && g > 180 && b > 170 && r < 190) cyan++;
        if (a > 100 && r < 50 && g < 50 && b < 50) dark++;
        if (a > 100 && r > 160 && b > 140 && g < 170) magenta++;
      }
      expect(clear, greaterThan(7000));
      expect(cyan, greaterThan(10));
      expect(
        dark,
        greaterThan(30),
        reason: 'Clear wallpaper silhouette remains',
      );
      expect(magenta, greaterThan(5));
    });
  }

  test(
    'small beside mode uses the display lettering for time and caption',
    () async {
      final actual = await _render(
        size: const Size(240, 100),
        beside: true,
        effects: const SkinEffects(neonDisplay: true, outlinedReadouts: false),
      );
      expect(
        actual,
        isNot(
          await _render(
            size: const Size(240, 100),
            beside: true,
            effects: const SkinEffects(
              neonDisplay: true,
              outlinedReadouts: false,
            ),
            family: 'Figtree',
          ),
        ),
      );
      expect(await _rgba(actual), isNotEmpty);
    },
  );

  test('omitted and false effect preserve existing launcher pixels', () async {
    for (final transparent in [false, true]) {
      expect(
        await _render(transparent: transparent, effects: const SkinEffects()),
        await _render(
          transparent: transparent,
          effects: const SkinEffects(neonDisplay: false),
        ),
      );
    }
  });
}
