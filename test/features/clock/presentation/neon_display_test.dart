// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/clock_readability.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/clock/presentation/neon_display_text.dart';

import '../../../helpers/m2_home_fixture.dart';
import '../../../helpers/m2_test_harness.dart';

const _typography = SkinTypography(
  fontFamily: 'Figtree',
  displayFontFamily: 'ChronoNeon',
  headingWeight: FontWeight.w400,
  bodyWeight: FontWeight.w400,
);

Future<Uint8List> _capture(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('neon-capture')),
      );
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return bytes!.buffer.asUint8List();
    }))!;

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });

  test('neon display remains opt-in', () {
    expect(const SkinEffects().neonDisplay, isFalse);
    expect(SkinEffects.fromJson({}).neonDisplay, isFalse);
    expect(SkinEffects.fromJson({'neonDisplay': null}).neonDisplay, isFalse);
    expect(SkinEffects.fromJson({'neonDisplay': true}).neonDisplay, isTrue);
  });

  test(
    'loaded source font has tabular advances and real horizontal gaps',
    () async {
      for (final digit in '0123456789'.split('')) {
        final painter = TextPainter(
          text: TextSpan(
            text: digit,
            style: const TextStyle(
              fontFamily: 'ChronoNeon',
              fontSize: 100,
              color: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        expect(
          painter.width,
          closeTo(68, .01),
          reason: 'A fallback face must fail',
        );
        painter.dispose();
      }
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = TextPainter(
        text: const TextSpan(
          text: '0',
          style: TextStyle(
            fontFamily: 'ChronoNeon',
            fontSize: 100,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset.zero);
      painter.dispose();
      final picture = recorder.endRecording();
      final image = await picture.toImage(68, 100);
      picture.dispose();
      final bytes =
          (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
      image.dispose();
      final rows = List.generate(100, (y) {
        var ink = 0;
        for (var x = 0; x < 68; x++) {
          ink += bytes[(y * 68 + x) * 4 + 3];
        }
        return ink;
      });
      final top = rows.indexWhere((ink) => ink > 0);
      final bottom = rows.lastIndexWhere((ink) => ink > 0);
      expect(bottom - top, greaterThan(70));
      expect(
        rows.sublist(top, bottom).where((ink) => ink == 0).length,
        greaterThanOrEqualTo(8),
        reason: 'Slat gaps must survive actual rasterization',
      );
    },
  );

  testWidgets(
    'real clock strings and title retain semantics and panel contrast',
    (tester) async {
      final semantics = tester.ensureSemantics();
      for (final panels in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getTheme(AppSkin.cyberpunk, Brightness.light),
            home: Scaffold(
              body: HelioDigitalSolar(
                solarTime: DateTime(2026, 11, 6, 22, 10),
                loading: false,
                clockTheme: ThemeService.getClockTheme(
                  AppSkin.cyberpunk,
                  Brightness.light,
                ),
                typography: _typography,
                neonDisplay: true,
                outlinedReadouts: false,
                readabilityPanels: panels,
              ),
            ),
          ),
        );
        expect(find.bySemanticsLabel('Solar time 22:10:00'), findsOneWidget);
        expect(find.bySemanticsLabel('SOLAR TIME'), findsOneWidget);
        final text = tester.widget<Text>(find.text('22:10:00'));
        expect(text.style!.fontFamily, 'ChronoNeon');
        if (panels) {
          final scheme =
              ThemeService.getTheme(
                AppSkin.cyberpunk,
                Brightness.light,
              ).colorScheme;
          expect(text.style!.foreground, isNull);
          expect(
            ClockReadability.contrast(text.style!.color!, scheme.surface),
            greaterThanOrEqualTo(4.5),
          );
        } else {
          expect(find.byType(ShaderMask), findsNWidgets(2));
          expect(text.style!.shadows, hasLength(2));
        }
        expect(tester.takeException(), isNull);
      }
      semantics.dispose();
    },
  );

  testWidgets(
    'large text wraps the measured dynamic value without losing semantics',
    (tester) async {
      final semantics = tester.ensureSemantics();
      for (final loading in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: SizedBox(
                  width: 220,
                  child: HelioDigitalSolar(
                    solarTime: DateTime(2026, 11, 6, 22, 10, 37),
                    loading: loading,
                    clockTheme: ThemeService.getClockTheme(
                      AppSkin.cyberpunk,
                      Brightness.dark,
                    ),
                    typography: _typography,
                    neonDisplay: true,
                    readabilityPanels: false,
                    outlinedReadouts: false,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(
          find.bySemanticsLabel(
            loading
                ? 'Solar time: waiting for location'
                : 'Solar time 22:10:37',
          ),
          findsOneWidget,
        );
        expect(find.text(loading ? '—:—' : '22:10'), findsOneWidget);
        expect(find.text(loading ? '——' : '37 s'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      semantics.dispose();
    },
  );

  testWidgets(
    'omitted and explicit false preserve the existing rendered pixels',
    (tester) async {
      Future<Uint8List> render({bool? enabled}) async {
        final theme = ThemeService.getClockTheme(
          AppSkin.helio,
          Brightness.light,
        );
        final type =
            ThemeService.getSkinConfiguration(AppSkin.helio).typography;
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('neon-capture'),
            child: MaterialApp(
              home: Scaffold(
                body:
                    enabled == null
                        ? HelioDigitalSolar(
                          solarTime: DateTime(2026, 11, 6, 22, 10),
                          loading: false,
                          clockTheme: theme,
                          typography: type,
                        )
                        : HelioDigitalSolar(
                          solarTime: DateTime(2026, 11, 6, 22, 10),
                          loading: false,
                          clockTheme: theme,
                          typography: type,
                          neonDisplay: enabled,
                        ),
              ),
            ),
          ),
        );
        await tester.pump();
        return _capture(tester);
      }

      expect(await render(), await render(enabled: false));
    },
  );

  testWidgets(
    'ClockHomeView forwards the opt-in and keeps metadata in the body family',
    (tester) async {
      await pumpM2Home(
        tester,
        skin: AppSkin.cyberpunk,
        preferences: m2Preferences(readabilityPanels: false, showMap: false),
        solarTime: DateTime.utc(2026, 11, 6, 22, 10, 37),
      );
      expect(
        tester
            .widget<HelioDigitalSolar>(find.byType(HelioDigitalSolar))
            .neonDisplay,
        isTrue,
      );
      expect(
        tester.widget<Text>(find.text('22:10:37')).style!.fontFamily,
        'ChronoNeon',
      );
      expect(find.byType(NeonDisplayText), findsNWidgets(2));
      expect(
        tester.widget<Text>(find.text('Local  12:00:00')).style!.fontFamily,
        'Figtree',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
