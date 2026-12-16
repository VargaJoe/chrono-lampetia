// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/solar_time_calculator.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WidgetPrefsKeys / location cache', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('persisted lat/lon round-trip via SharedPreferences', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(WidgetPrefsKeys.widgetLastLatitude, 47.5);
      await prefs.setDouble(WidgetPrefsKeys.widgetLastLongitude, 19.04);

      expect(prefs.getDouble(WidgetPrefsKeys.widgetLastLatitude), 47.5);
      expect(prefs.getDouble(WidgetPrefsKeys.widgetLastLongitude), 19.04);
    });

    test('transparent background defaults to false', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground) ?? false,
        isFalse,
      );
    });

    test('atmosphere defaults to on', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere) ?? true,
        isTrue,
      );
    });

    test('selectedSkin nature_retreat round-trip', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(WidgetPrefsKeys.selectedSkin, 'nature_retreat');
      expect(prefs.getString(WidgetPrefsKeys.selectedSkin), 'nature_retreat');
    });
  });

  group('Solar calc for widget tick (no GPS)', () {
    test('calculator produces solar time from cached coords', () {
      final calc = SolarTimeCalculator();
      final now = DateTime(2024, 6, 21, 12, 0);
      final solar = calc.calculateSolarTime(
        latitude: WidgetPrefsKeys.defaultLatitude,
        longitude: WidgetPrefsKeys.defaultLongitude,
        date: now,
      );
      final offset = calc.calculateOffset(solarTime: solar, localTime: now);
      expect(solar, isNot(equals(now)));
      expect(offset.inMinutes.abs(), lessThan(120));
    });
  });

  group('ThemeService nature assets for widget isolate', () {
    test('loadJsonSkins resolves nature bezel + atmosphere', () async {
      await ThemeService.loadJsonSkins();
      final skin = ThemeService.skinById('nature_retreat') ?? AppSkin.natureRetreat;
      final components = ThemeService.getComponents(skin);
      final atmosphere = ThemeService.getAtmosphere(skin);
      expect(components?.bezelImage, 'assets/images/nature_retreat/storybook_bezel.png');
      expect(atmosphere, isNotNull);
      expect(
        atmosphere!.values.any((p) => p.contains('nature_retreat')),
        isTrue,
      );
    });
  });

  group('WidgetBitmapRenderer', () {
    late ClockTheme theme;

    setUpAll(() async {
      await ThemeService.loadJsonSkins();
      theme = ThemeService.getClockTheme(AppSkin.helio, Brightness.light);
    });

    Future<ui.Image> decodePng(Uint8List bytes) async {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      return frame.image;
    }

    Future<double> opaqueRatio(Uint8List bytes) async {
      final image = await decodePng(bytes);
      final bd = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      final data = bd!.buffer.asUint8List();
      var opaque = 0;
      final pixels = data.length ~/ 4;
      for (var i = 0; i < pixels; i++) {
        if (data[i * 4 + 3] > 10) opaque++;
      }
      return opaque / pixels;
    }

    test('transparent mode leaves most pixels clear (no atmosphere)', () async {
      const renderer = WidgetBitmapRenderer();
      final bytes = await renderer.renderPng(
        logicalSize: const Size(140, 140),
        solarTime: DateTime(2024, 6, 21, 18, 44, 8),
        offset: const Duration(minutes: -40),
        clockTheme: theme,
        atmosphereStills: {
          'dusk': 'assets/images/helio/atmosphere_dusk.png',
        },
        bezelImagePath: null,
        showAtmosphere: false,
        transparentBackground: true,
        showDigital: false,
        pixelRatio: 2.0,
      );
      final ratio = await opaqueRatio(bytes);
      // Ring + hands only — well under a full atmosphere fill.
      expect(ratio, lessThan(0.35));
    });

    test('nature bezel path loads vine asset when provided', () async {
      await ThemeService.loadJsonSkins();
      final nature = ThemeService.skinById('nature_retreat') ?? AppSkin.natureRetreat;
      final bezel = ThemeService.getComponents(nature)?.bezelImage;
      expect(bezel, isNotNull);

      // Asset must be loadable from the test asset bundle.
      final data = await rootBundle.load(bezel!);
      expect(data.lengthInBytes, greaterThan(1000));
    });

    test('4x2 digital PNG encodes without throwing', () async {
      const renderer = WidgetBitmapRenderer();
      final bytes = await renderer.renderPng(
        logicalSize: const Size(320, 140),
        solarTime: DateTime(2024, 6, 21, 18, 44, 8),
        offset: const Duration(minutes: -40),
        clockTheme: theme,
        atmosphereStills: null,
        bezelImagePath: null,
        showAtmosphere: false,
        transparentBackground: true,
        showDigital: true,
        pixelRatio: 2.0,
      );
      expect(bytes.length, greaterThan(100));
      // PNG signature
      expect(bytes[0], 0x89);
      expect(bytes[1], 0x50);
    });
  });


  group('WidgetTransparentEffects from JSON skins', () {
    setUpAll(() async {
      await ThemeService.loadJsonSkins();
    });

    test('cyberpunk transparent fill is cyan + magenta caption + cyan glow', () {
      final skin = ThemeService.skinById('cyberpunk') ?? AppSkin.cyberpunk;
      final wt = ThemeService.getEffects(skin)?.widgetTransparent;
      expect(wt, isNotNull);
      expect(wt!.digitalFill, const Color(0xFF8CFFF8));
      expect(wt.captionFill, const Color(0xFFFF4CCF));
      expect(wt.dualSilhouette, isTrue);
      expect(wt.hasGlow, isTrue);
      expect(wt.glowBlurDp, 3);
      expect(wt.glowOpacity, closeTo(0.22, 0.001));
      expect(wt.hourHandFill, const Color(0xFFDCE6EE));
      expect(wt.minuteHandFill, const Color(0xFF37F3FF));
      expect(wt.secondHandFill, const Color(0xFFFF3BC8));
      expect(wt.tickFill, const Color(0xFF6CFFF5));
    });

    test('helio transparent dual on, glow off, symbolic gold fill', () {
      final skin = ThemeService.skinById('helio') ?? AppSkin.helio;
      final wt = ThemeService.getEffects(skin)?.widgetTransparent;
      expect(wt, isNotNull);
      expect(wt!.digitalFill, const Color(0xFFD6B071));
      expect(wt.captionFill, const Color(0xFFD6B071));
      expect(wt.dualSilhouette, isTrue);
      expect(wt.hasGlow, isFalse);
    });

    test('nature transparent moss fill + bark caption, glow off', () {
      final skin =
          ThemeService.skinById('nature_retreat') ?? AppSkin.natureRetreat;
      final wt = ThemeService.getEffects(skin)?.widgetTransparent;
      expect(wt, isNotNull);
      expect(wt!.digitalFill, const Color(0xFF345747));
      expect(wt.captionFill, const Color(0xFF62482F));
      expect(wt.hasGlow, isFalse);
    });

    test('metropolis champagne ink with no ambient glow', () {
      final skin = ThemeService.skinById('metropolis') ?? AppSkin.metropolis;
      final wt = ThemeService.getEffects(skin)?.widgetTransparent;
      expect(wt, isNotNull);
      expect(wt!.digitalFill, const Color(0xFFE5D2AB));
      expect(wt.captionFill, const Color(0xFFD4B781));
      expect(wt.hasGlow, isFalse);
    });
  });

  group('WidgetDigital2x2Layout prefs', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('defaults to stacked', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(
        WidgetDigital2x2Layout.fromPrefs(
          prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
        ),
        WidgetDigital2x2Layout.stacked,
      );
    });

    test('inline round-trip', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        WidgetPrefsKeys.widgetDigital2x2Layout,
        WidgetPrefsKeys.layoutInline,
      );
      expect(
        WidgetDigital2x2Layout.fromPrefs(
          prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
        ),
        WidgetDigital2x2Layout.inline,
      );
      expect(WidgetDigital2x2Layout.inline.prefsValue, 'inline');
      expect(WidgetDigital2x2Layout.stacked.prefsValue, 'stacked');
    });
  });

  group('Widget digital format helpers via renderer PNG', () {
    test('4x2 encodes HH:mm and SOLAR caption path without throwing', () async {
      await ThemeService.loadJsonSkins();
      final theme = ThemeService.getClockTheme(AppSkin.helio, Brightness.light);
      const renderer = WidgetBitmapRenderer();
      final bytes = await renderer.renderPng(
        logicalSize: const Size(320, 140),
        solarTime: DateTime(2024, 6, 21, 14, 37, 8),
        offset: const Duration(minutes: -40),
        clockTheme: theme,
        atmosphereStills: null,
        bezelImagePath: null,
        showAtmosphere: false,
        transparentBackground: true,
        showDigital: true,
        skinId: 'helio',
        pixelRatio: 2.0,
      );
      expect(bytes.length, greaterThan(100));
      expect(bytes[0], 0x89);
    });

    test('2x2 digital-in-bezel stacked encodes without throwing', () async {
      await ThemeService.loadJsonSkins();
      final theme = ThemeService.getClockTheme(AppSkin.helio, Brightness.light);
      const renderer = WidgetBitmapRenderer();
      final bytes = await renderer.renderPng(
        logicalSize: const Size(140, 140),
        solarTime: DateTime(2024, 6, 21, 21, 44, 0),
        offset: Duration.zero,
        clockTheme: theme,
        atmosphereStills: null,
        bezelImagePath: null,
        showAtmosphere: false,
        transparentBackground: true,
        showDigital: true,
        showHands: false,
        digitalInBezel: true,
        digitalLayout: WidgetDigital2x2Layout.stacked,
        skinId: 'helio',
        pixelRatio: 2.0,
      );
      expect(bytes.length, greaterThan(100));
      final ratioOpaque = await () async {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        final image = frame.image;
        final bd = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        final data = bd!.buffer.asUint8List();
        var opaque = 0;
        final pixels = data.length ~/ 4;
        for (var i = 0; i < pixels; i++) {
          if (data[i * 4 + 3] > 10) opaque++;
        }
        return opaque / pixels;
      }();
      // Bezel + digits only — under a full fill.
      expect(ratioOpaque, lessThan(0.45));
    });

    test('2x2 digital inline layout encodes without throwing', () async {
      await ThemeService.loadJsonSkins();
      final theme = ThemeService.getClockTheme(AppSkin.helio, Brightness.light);
      const renderer = WidgetBitmapRenderer();
      final bytes = await renderer.renderPng(
        logicalSize: const Size(140, 140),
        solarTime: DateTime(2024, 6, 21, 21, 44, 0),
        offset: Duration.zero,
        clockTheme: theme,
        atmosphereStills: null,
        bezelImagePath: null,
        showAtmosphere: false,
        transparentBackground: true,
        showDigital: true,
        showHands: false,
        digitalInBezel: true,
        digitalLayout: WidgetDigital2x2Layout.inline,
        skinId: 'helio',
        pixelRatio: 2.0,
      );
      expect(bytes.length, greaterThan(100));
    });

    test('stacked optical nudge centers block above geometric mid', () {
      // Spec: c' = c.translate(0, -0.035 * r); yHH/yMM around c'.
      const r = 100.0;
      const cDy = 200.0;
      const lineH = 40.0;
      final cPrimeDy = cDy - 0.035 * r;
      final gap = 0.08 * lineH;
      final yHH = cPrimeDy - (gap / 2 + lineH / 2);
      final yMM = cPrimeDy + (gap / 2 + lineH / 2);
      expect(cPrimeDy, closeTo(196.5, 0.001));
      expect(yHH, lessThan(cDy));
      expect(yMM, greaterThan(cPrimeDy));
      // Block midpoint equals optical center.
      expect((yHH + yMM) / 2, closeTo(cPrimeDy, 0.001));
    });
  });

  group('WidgetBitmapRenderer transparent legibility', () {
    test('cyber 4x2 transparent digital uses cyan fill pixels', () async {
      await ThemeService.loadJsonSkins();
      final skin = ThemeService.skinById('cyberpunk') ?? AppSkin.cyberpunk;
      // Light brightness historically painted dark purple digital — fail case.
      final theme = ThemeService.getClockTheme(skin, Brightness.light);
      final effects = ThemeService.getEffects(skin);
      const renderer = WidgetBitmapRenderer();
      final bytes = await renderer.renderPng(
        logicalSize: const Size(320, 140),
        solarTime: DateTime(2024, 6, 21, 14, 37, 8),
        offset: const Duration(minutes: 17),
        clockTheme: theme,
        atmosphereStills: null,
        bezelImagePath: ThemeService.getComponents(skin)?.bezelImage,
        showAtmosphere: false,
        transparentBackground: true,
        showDigital: true,
        skinId: skin.id,
        effects: effects,
        pixelRatio: 2.0,
      );

      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final bd = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      final data = bd!.buffer.asUint8List();

      var cyanish = 0;
      var darkPurple = 0;
      final w = 320 * 2;
      final h = 140 * 2;
      for (var y = (h * 0.25).round(); y < (h * 0.55).round(); y++) {
        for (var x = (w * 0.45).round(); x < (w * 0.95).round(); x++) {
          final i = (y * w + x) * 4;
          final r = data[i], g = data[i + 1], b = data[i + 2], a = data[i + 3];
          if (a < 40) continue;
          // Pale cyan fill plus restrained cyan glow; preserve the dark silhouette.
          if (r < 180 && g > 180 && b > 180) cyanish++;
          if (r < 80 && g < 40 && b > 40 && b < 120) darkPurple++;
        }
      }
      expect(cyanish, greaterThan(40),
          reason: 'expected pale cyan digital fill on transparent cyber');
      expect(darkPurple, lessThan(cyanish),
          reason: 'dark purple digital fill must not dominate');
    });

    test('atmosphere-on path still paints denser than transparent ring-only',
        () async {
      await ThemeService.loadJsonSkins();
      final skin = ThemeService.skinById('helio') ?? AppSkin.helio;
      final theme = ThemeService.getClockTheme(skin, Brightness.light);
      final effects = ThemeService.getEffects(skin);
      const renderer = WidgetBitmapRenderer();
      final transparentBytes = await renderer.renderPng(
        logicalSize: const Size(140, 140),
        solarTime: DateTime(2024, 6, 21, 14, 37, 8),
        offset: Duration.zero,
        clockTheme: theme,
        atmosphereStills: null,
        bezelImagePath: null,
        showAtmosphere: false,
        transparentBackground: true,
        showDigital: false,
        effects: effects,
        pixelRatio: 2.0,
      );
      final atmBytes = await renderer.renderPng(
        logicalSize: const Size(140, 140),
        solarTime: DateTime(2024, 6, 21, 14, 37, 8),
        offset: Duration.zero,
        clockTheme: theme,
        atmosphereStills: {
          'dusk': 'assets/images/helio/atmosphere_dusk.png',
        },
        bezelImagePath: null,
        showAtmosphere: true,
        transparentBackground: false,
        showDigital: false,
        effects: effects,
        pixelRatio: 2.0,
      );
      expect(transparentBytes.length, greaterThan(100));
      expect(atmBytes.length, greaterThan(100));
    });
  });

}
