// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/atmosphere.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/platform/home_widget/solar_home_widget_service.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';

import '../../helpers/m2_test_harness.dart';

Future<Uint8List> _rgba(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<Uint8List> _widget(
  AppSkin skin,
  DateTime time, {
  String face = 'handsOnly',
  bool hands = false,
  bool atmosphere = false,
  bool transparent = false,
}) {
  final config = ThemeService.getSkinConfiguration(skin);
  return const WidgetBitmapRenderer().renderPng(
    logicalSize: const Size(140, 140),
    solarTime: time,
    offset: Duration.zero,
    clockTheme: ThemeService.getClockTheme(skin, Brightness.light),
    // Isolate the dial from a skin's optional full-widget solid backdrop.
    backgroundColor: const Color(0x00000000),
    atmosphereStills: atmosphere ? config.atmosphere : null,
    bezelImagePath: config.components?.bezelImage,
    // Keep normal dial treatment when no background is supplied to isolate it.
    showAtmosphere: true,
    transparentBackground: transparent,
    showDigital: false,
    showHands: hands,
    clockFace: face,
    skinId: skin.id,
    effects: config.effects,
    components: config.components,
    handStyle: config.effects?.handStyle,
    clockFaceImagePath: ThemeService.getClockFaceImage(skin),
    displayFontFamily:
        config.typography.displayFontFamily ?? config.typography.fontFamily,
    pixelRatio: 1,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'configured variable display weight changes real widget glyph pixels',
    () async {
      Future<Uint8List> render(int weight) =>
          const WidgetBitmapRenderer().renderPng(
            logicalSize: const Size(180, 180),
            solarTime: DateTime.utc(2026, 6, 21, 10, 10),
            offset: Duration.zero,
            clockTheme: ThemeService.getClockTheme(
              AppSkin.helio,
              Brightness.light,
            ),
            atmosphereStills: null,
            bezelImagePath: null,
            showAtmosphere: true,
            transparentBackground: false,
            showDigital: true,
            showHands: false,
            digitalInBezel: true,
            clockFace: 'handsOnly',
            displayFontFamily: 'Fraunces',
            displayFontWeight: weight,
            effects: const SkinEffects(outlinedReadouts: false),
            pixelRatio: 1,
          );
      expect(await render(400), isNot(await render(900)));
    },
  );

  test(
    'atmosphere-off uses the same clear dial treatment as transparent mode',
    () async {
      final config = ThemeService.getSkinConfiguration(AppSkin.helio);
      Future<Uint8List> render(bool transparent) =>
          const WidgetBitmapRenderer().renderPng(
            logicalSize: const Size(140, 140),
            solarTime: DateTime.utc(2026, 6, 21, 3, 17),
            offset: Duration.zero,
            clockTheme: ThemeService.getClockTheme(
              AppSkin.helio,
              Brightness.light,
            ),
            atmosphereStills: config.atmosphere,
            bezelImagePath: null,
            showAtmosphere: false,
            transparentBackground: transparent,
            showDigital: false,
            skinId: 'helio',
            effects: config.effects,
            pixelRatio: 1,
          );
      expect(await render(false), await render(true));
    },
  );

  test(
    'bundled widget IDs cannot override JSON transparent digital colors',
    () async {
      final theme = ThemeService.getClockTheme(AppSkin.helio, Brightness.light);
      final bytes = await const WidgetBitmapRenderer().renderPng(
        logicalSize: const Size(180, 180),
        solarTime: DateTime.utc(2026, 6, 21, 12, 34),
        offset: Duration.zero,
        clockTheme: theme,
        atmosphereStills: null,
        bezelImagePath: null,
        showAtmosphere: false,
        transparentBackground: true,
        showDigital: true,
        showHands: false,
        digitalInBezel: true,
        skinId: 'helio',
        clockFace: 'handsOnly',
        pixelRatio: 1,
        effects: const SkinEffects(
          widgetTransparent: WidgetTransparentEffects(
            digitalFill: Color(0xFFFF00FF),
            dualSilhouette: false,
            handOutline: false,
          ),
        ),
      );
      final pixels = await _rgba(bytes);
      var configuredPixels = 0;
      for (var i = 0; i < pixels.length; i += 4) {
        if (pixels[i] > 240 &&
            pixels[i + 1] < 10 &&
            pixels[i + 2] > 240 &&
            pixels[i + 3] > 240) {
          configuredPixels++;
        }
      }
      expect(configuredPixels, greaterThan(100));
    },
  );

  test(
    'widget honors saved System/Light/Dark, legacy and damaged settings',
    () async {
      for (final platform in Brightness.values) {
        for (final mode in [0, 1, 2, 999]) {
          SharedPreferences.setMockInitialValues({
            'displaySettings.v1': jsonEncode({'themeMode': mode}),
            'themeMode': 2,
          });
          final prefs = await SharedPreferences.getInstance();
          expect(
            SolarHomeWidgetService.resolveBrightness(prefs, platform),
            mode == 1
                ? Brightness.light
                : mode == 2
                ? Brightness.dark
                : platform,
          );
        }
      }
      SharedPreferences.setMockInitialValues({
        'displaySettings.v1': 'broken',
        'themeMode': 1,
      });
      final prefs = await SharedPreferences.getInstance();
      expect(
        SolarHomeWidgetService.resolveBrightness(prefs, Brightness.dark),
        Brightness.light,
      );
      expect(prefs.getString('displaySettings.v1'), 'broken');
    },
  );

  for (final skin in [
    AppSkin.helio,
    AppSkin.natureRetreat,
    AppSkin.metropolis,
    AppSkin.cyberpunk,
    AppSkin.classic,
    AppSkin.minimal,
  ]) {
    test(
      '${skin.id}: every declared widget face uses production dial and hand art',
      () async {
        final config = ThemeService.getSkinConfiguration(skin);
        final components = config.components;
        final paths = [
          ThemeService.getClockFaceImage(skin),
          components?.bezelImage,
          components?.hourHandImage,
          components?.minuteHandImage,
          components?.secondHandImage,
          components?.centerHubImage,
          components?.tickImage,
          components?.overlayImage,
        ];
        final images = await Future.wait(
          paths.map(
            (p) => p == null ? Future<ui.Image?>.value() : loadImage(p),
          ),
        );
        final variants = <String>{};
        try {
          for (final face in config.availableClockFaces) {
            final time = DateTime.utc(2026, 6, 21, 3, 17, 41);
            final actual = await _rgba(
              await _widget(skin, time, face: face, hands: true),
            );
            final recorder = ui.PictureRecorder();
            ClockPainter(
              time: time,
              theme: ThemeService.getClockTheme(skin, Brightness.light),
              clockFace: face,
              clockFaceImage: images[0],
              bezelImage: images[1],
              hourHandImage: images[2],
              minuteHandImage: images[3],
              secondHandImage: images[4],
              centerHubImage: images[5],
              tickImage: images[6],
              overlayImage: images[7],
              minimalStyle: config.effects?.minimalStyle,
              handStyle: config.effects?.handStyle ?? 'instrument',
              numeralStyle: config.effects?.numeralStyle ?? 'arabic',
              displayFontFamily:
                  config.typography.displayFontFamily ??
                  config.typography.fontFamily,
              glowMaxOpacity: config.effects?.glowMaxOpacity,
              markingsRadius: components?.markingsRadius,
              bezelReplacesBorder:
                  config.effects?.bezelReplacesBorder == true ||
                  images[1] != null,
              faceMaskTransparent: components?.faceIsTransparent == true,
              showSecondsHand: false,
            ).paint(Canvas(recorder), const Size(140, 140));
            final picture = recorder.endRecording();
            final image = await picture.toImage(140, 140);
            final expected = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            expect(
              actual,
              expected!.buffer.asUint8List(),
              reason: '${skin.id} $face',
            );
            expect(
              variants.add(base64Encode(actual)),
              isTrue,
              reason: '$face must be distinct',
            );
            image.dispose();
            picture.dispose();
          }
        } finally {
          for (final image in images) {
            image?.dispose();
          }
        }
      },
    );
  }

  for (final skin in [AppSkin.helio, AppSkin.natureRetreat]) {
    for (final hour in [0.0, 6.0, 9.0, 12.0, 18.5, 21.0]) {
      testWidgets(
        '${skin.id} widget atmosphere matches app at $hour solar hours',
        (tester) async {
          tester.view.physicalSize = const Size(140, 140);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final config = ThemeService.getSkinConfiguration(skin);
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('scene'),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: AtmosphereBackdrop(
                  stills: config.atmosphere!,
                  fixedScene: config.effects?.fixedScene,
                  solarHour: hour,
                  isDark: false,
                ),
              ),
            ),
          );
          await tester.runAsync(() async {
            final context = tester.element(find.byType(AtmosphereBackdrop));
            for (final path in config.atmosphere!.values.toSet()) {
              await precacheImage(AssetImage(path), context);
            }
          });
          await tester.pumpAndSettle();
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('scene')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final expected =
                (await image.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                ))!.buffer.asUint8List();
            image.dispose();
            final actual = await _rgba(
              await _widget(
                skin,
                DateTime.utc(
                  2026,
                  6,
                  21,
                  hour.floor(),
                  ((hour % 1) * 60).round(),
                ),
                atmosphere: true,
              ),
            );
            // Layer opacity may round a channel differently; compare all scene pixels.
            var maxDifference = 0;
            for (var i = 0; i < actual.length; i++) {
              final difference = (actual[i] - expected[i]).abs();
              if (difference > maxDifference) maxDifference = difference;
            }
            expect(maxDifference, lessThanOrEqualTo(1));
          });
        },
      );
    }
  }
}
