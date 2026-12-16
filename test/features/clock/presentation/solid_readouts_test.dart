// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/clock_readability.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/clock/presentation/skin_text.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';

import '../../../helpers/m2_home_fixture.dart';
import '../../../helpers/m2_test_harness.dart';

Finder _readout(String text) => find.byWidgetPredicate(
  (widget) => widget is SkinText && widget.text == text,
);

Future<void> _export(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('EXPORT_SOLID_READOUTS')) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('m2-capture')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('build/skin-review/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });
  tearDown(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  for (final outlined in [true, false]) {
    testWidgets(
      'readout capability preserves defaults and opts into solid type $outlined',
      (tester) async {
        const typography = SkinTypography(
          fontFamily: 'Figtree',
          displayFontFamily: 'Fraunces',
          headingWeight: FontWeight.w400,
          bodyWeight: FontWeight.w400,
        );
        final semantics = tester.ensureSemantics();
        final theme = ThemeService.getClockTheme(
          AppSkin.helio,
          Brightness.light,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getTheme(AppSkin.helio, Brightness.light),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 340,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HelioDigitalSolar(
                        solarTime: DateTime(2026, 11, 6, 10, 10),
                        loading: false,
                        clockTheme: theme,
                        typography: typography,
                        readabilityPanels: false,
                        outlinedReadouts: outlined,
                      ),
                      HelioMetaLines(
                        offset: '+00:34:56',
                        showLocal: true,
                        localTime: DateTime(2026, 11, 6, 9, 35, 4),
                        coords: '47.50°N 19.04°E',
                        error: 'Location notice',
                        fixedTime: true,
                        clockTheme: theme,
                        typography: typography,
                        readabilityPanels: false,
                        outlinedReadouts: outlined,
                        offsetBadge: !outlined,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final digits = tester.widget<SkinText>(_readout('10:10:00'));
        expect(digits.style.fontFamily, 'Fraunces');
        expect(
          digits.style.fontWeight,
          outlined ? FontWeight.w600 : FontWeight.w400,
        );
        expect(digits.outlined, outlined);
        expect(
          find.byKey(const ValueKey('solar-offset-badge')),
          outlined ? findsNothing : findsOneWidget,
        );
        expect(find.bySemanticsLabel('Solar time 10:10:00'), findsOneWidget);
        expect(find.bySemanticsLabel('SOLAR TIME'), findsOneWidget);
        for (final value in [
          '+00:34:56',
          'Local  09:35:04',
          '47.50°N 19.04°E',
          'Location notice',
          'FIXED TIME',
        ]) {
          expect(_readout(value), findsOneWidget);
        }
        if (!outlined) {
          expect(
            digits.style.fontVariations,
            contains(const FontVariation('wght', 400)),
          );
          for (final text in tester.widgetList<SkinText>(
            find.byType(SkinText),
          )) {
            expect(text.outlined, isFalse);
            expect(
              text.style.foreground,
              isNull,
              reason: 'Glyphs retain their solid fill.',
            );
            expect(text.style.shadows, hasLength(1));
            expect(text.style.shadows!.single.blurRadius, greaterThan(2));
          }
          expect(find.text('10:10:00'), findsOneWidget);
          final badge = tester.widget<Container>(
            find.byKey(const ValueKey('solar-offset-badge')),
          );
          final decoration = badge.decoration! as BoxDecoration;
          expect(
            (decoration.border! as Border).top.width,
            lessThanOrEqualTo(1),
          );
          expect(decoration.color!.a, lessThan(.25));
        }
        semantics.dispose();
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final brightness in Brightness.values) {
    for (final hour in [0, 12]) {
      testWidgets(
        'solid Helio readouts remain legible in ${brightness.name} at $hour',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await pumpM2Home(
            tester,
            brightness: brightness,
            solarTime: DateTime.utc(2026, 11, 6, hour, 10),
            preferences: m2Preferences(readabilityPanels: false),
            fixedTime: false,
          );
          final text = tester.widget<SkinText>(
            _readout('${hour.toString().padLeft(2, '0')}:10:00'),
          );
          expect(text.outlined, isFalse);
          expect(
            text.style.fontWeight,
            ThemeService.getSkinConfiguration(
              AppSkin.helio,
            ).typography.headingWeight,
          );
          expect(
            text.style.color!.computeLuminance(),
            hour == 0 ? greaterThan(.4) : lessThan(.2),
            reason:
                'Solid ink follows the sky rather than a mismatched app theme.',
          );
          final readout = tester.widget<Container>(
            find.byKey(const ValueKey('clock-readout')),
          );
          expect((readout.decoration! as BoxDecoration).color!.a, 0);
          expect(
            find.byKey(const ValueKey('solar-offset-badge')),
            findsOneWidget,
          );
          expect(find.bySemanticsLabel('SOLAR TIME'), findsOneWidget);
          final selector = find.descendant(
            of: find.byKey(const ValueKey('location-selector')),
            matching: find.text('Budapest – Margitsziget'),
          );
          expect(tester.widget<Text>(selector).style!.shadows, hasLength(1));
          await _export(tester, 'solid-readouts-${brightness.name}-${hour}h');
          semantics.dispose();
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets(
    'solid readouts use the configured body family without a display override',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HelioDigitalSolar(
              solarTime: DateTime(2026, 11, 6, 10, 10),
              loading: false,
              clockTheme: ThemeService.getClockTheme(
                AppSkin.helio,
                Brightness.light,
              ),
              typography: const SkinTypography(
                fontFamily: 'Figtree',
                headingWeight: FontWeight.w500,
                bodyWeight: FontWeight.w400,
              ),
              outlinedReadouts: false,
            ),
          ),
        ),
      );
      final digits = tester.widget<SkinText>(_readout('10:10:00'));
      expect(digits.style.fontFamily, 'Figtree');
      expect(digits.style.fontWeight, FontWeight.w500);
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('solid offset capsule reflows at $size and 200% text', (
      tester,
    ) async {
      await pumpM2Home(
        tester,
        size: size,
        textScale: 2,
        preferences: m2Preferences(readabilityPanels: false, pinMap: true),
      );
      final badge = find.byKey(const ValueKey('solar-offset-badge'));
      expect(badge, findsOneWidget);
      final bounds = tester.getRect(badge);
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(size.width));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('location-actions')),
        80,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Manage locations').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'opaque panels retain their contrast and hidden components remain hidden',
    (tester) async {
      final preferences = m2Preferences(readabilityPanels: true);
      await pumpM2Home(
        tester,
        brightness: Brightness.light,
        solarTime: DateTime.utc(2026, 11, 6),
        preferences: preferences,
      );
      final readout = tester.widget<Container>(
        find.byKey(const ValueKey('clock-readout')),
      );
      final surface = (readout.decoration! as BoxDecoration).color!;
      expect(surface.a, 1);
      final text = find.descendant(
        of: find.byWidget(readout),
        matching: find.byType(SkinText),
      );
      for (final value in tester.widgetList<SkinText>(text)) {
        expect(value.outlined, isFalse);
        expect(
          ClockReadability.contrast(value.style.color!, surface),
          greaterThanOrEqualTo(4.5),
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpM2Home(
        tester,
        preferences: preferences.copyWith(
          componentVisibility: {
            ...preferences.componentVisibility,
            ClockComponent.solarTimeOffset: false,
            ClockComponent.localTime: false,
            ClockComponent.gpsLocation: false,
            ClockComponent.locationSelector: false,
            ClockComponent.locationMap: false,
          },
        ),
      );
      expect(find.byKey(const ValueKey('solar-offset-badge')), findsNothing);
      expect(_readout('Local  12:00:00'), findsNothing);
      expect(_readout('47.50°N   19.04°E'), findsNothing);
      expect(find.byKey(const ValueKey('home-map')), findsNothing);
      expect(find.byKey(const ValueKey('location-selector')), findsNothing);
      expect(find.byType(HelioDigitalSolar), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
