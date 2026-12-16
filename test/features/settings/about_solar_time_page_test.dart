// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/brand/app_brand.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/settings/presentation/about_solar_time_page.dart';
import '../../helpers/m2_test_harness.dart';

void main() {
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });
  testWidgets('About keeps its identity and education reachable at 200% text', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    final semantics = tester.ensureSemantics();
    try {
      for (final size in [const Size(320, 568), const Size(568, 320)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getTheme(
              AppSkin.natureRetreat,
              Brightness.dark,
            ),
            builder:
                (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
            home: AboutSolarTimePage(skin: AppSkin.natureRetreat),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel(
            '${AppBrand.name}, ornate solar clock wordmark',
          ),
          findsOneWidget,
        );
        expect(
          tester.getSize(find.byType(Image).first).width,
          lessThan(size.width),
        );
        await tester.scrollUntilVisible(
          find.text('Lampetia’s watch'),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Lampetia’s watch').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        for (final heading in [
          'A clock that follows the Sun',
          'Solar time and civil time',
          'Why the difference changes through the year',
          'Your device’s time zone and daylight saving',
          'Sunrise, solar noon and sunset',
          'Daylight and the polar regions',
          'Useful estimates, with real-world limits',
        ]) {
          await tester.scrollUntilVisible(
            find.text(heading),
            160,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.text(heading).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        // Keep the practical limits reachable after the brand introduction and
        // the full astronomy/time-zone explanation, even on a short viewport.
        await tester.scrollUntilVisible(
          find.textContaining(
            'These calculations use an astronomical approximation',
          ),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Hills, buildings,'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('View licences'),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('Chrono Lampetia Code License 1.0'), findsOneWidget);
        expect(find.textContaining('only at no charge'), findsOneWidget);
        expect(find.text(AppBrand.sourceUrl), findsOneWidget);
        expect(find.text('View licences').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('48px credits opens outside a short clipped map at 200% text', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(568, 320);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
        home: Scaffold(
          body: SizedBox(
            height: 80,
            child: ClipRect(child: solarMapAttribution()),
          ),
        ),
      ),
    );
    final credits = find.byTooltip('Map credits');
    expect(tester.getSize(credits), const Size(48, 48));
    await tester.tap(credits);
    await tester.pumpAndSettle();
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Close').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
