// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';

import '../../../helpers/m2_home_fixture.dart';
import '../../../helpers/m2_test_harness.dart';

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

  const coordinates = '47.50°N   19.04°E';
  final selector = find.byKey(const ValueKey('location-selector'));
  final plain = m2Preferences(readabilityPanels: false, showMap: false);

  test('long days wrap continuously into midnight sun', () {
    expect(solarArcSweep(math.pi / 2), math.pi / 2);
    expect(solarArcSweep(math.pi - 1e-8), closeTo(math.pi, 1e-6));
    expect(solarArcSweep(math.pi), math.pi);
  });

  for (final mode in Brightness.values) {
    testWidgets('Minimal $mode keeps the split solar time and footer aligned', (
      tester,
    ) async {
      String? selected;
      await pumpM2Home(
        tester,
        skin: AppSkin.minimal,
        brightness: mode,
        preferences: plain,
        locationTitle: 'Budapest',
        fixedTime: false,
        solarTime: DateTime.utc(2026, 1, 16, 10, 8, 36),
        localTime: DateTime(2026, 1, 16, 9, 33, 40),
        onLocationChanged: (value) => selected = value,
      );
      final colors = ThemeService.getSkinConfiguration(
        AppSkin.minimal,
      ).getColors(mode);
      expect(
        tester.getCenter(find.byType(AnalogClock)),
        const Offset(195, 216),
      );
      expect(find.bySemanticsLabel('Solar time 10:08:36'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('10:08')).style!.fontWeight,
        FontWeight.w300,
      );
      expect(tester.widget<Text>(find.text('36')).style!.color, colors.accent);
      expect(
        tester.widget<Text>(find.text('SOLAR TIME')).style!.color,
        colors.primary,
      );
      expect(tester.getCenter(find.text('09:33:40')).dx, closeTo(112, 1));
      expect(tester.getCenter(find.text('+00:34:56')).dx, closeTo(278, 1));
      expect(
        find.descendant(of: selector, matching: find.text(coordinates)),
        findsOneWidget,
      );
      expect(tester.getBottomLeft(selector).dy, closeTo(828, 1));
      for (final action in ['Today', 'Settings']) {
        expect(find.byTooltip(action).hitTestable(), findsOneWidget);
      }
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('GPS'));
      await tester.pumpAndSettle();
      expect(selected, 'gps');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Coordinates remain independent of the selector and time switches',
    (tester) async {
      await pumpM2Home(
        tester,
        skin: AppSkin.minimal,
        preferences: plain.copyWith(
          componentVisibility: {
            ...plain.componentVisibility,
            ClockComponent.analogClock: false,
            ClockComponent.locationSelector: false,
            ClockComponent.localTime: false,
          },
        ),
      );
      expect(find.byType(AnalogClock), findsNothing);
      expect(find.byKey(const ValueKey('primary-clock')), findsOneWidget);
      expect(find.text('LOCAL TIME'), findsNothing);
      expect(find.text('OFFSET'), findsOneWidget);
      expect(find.text('FIXED TIME'), findsOneWidget);
      expect(selector, findsNothing);
      expect(find.text(coordinates), findsOneWidget);
      await pumpM2Home(
        tester,
        skin: AppSkin.minimal,
        preferences: plain.copyWith(
          componentVisibility: {
            ...plain.componentVisibility,
            ClockComponent.digitalClock: false,
            ClockComponent.gpsLocation: false,
            ClockComponent.solarTimeOffset: false,
          },
        ),
      );
      expect(find.text('SOLAR TIME'), findsNothing);
      expect(find.text('OFFSET'), findsNothing);
      expect(find.text('LOCAL TIME'), findsOneWidget);
      expect(selector, findsOneWidget);
      expect(find.text(coordinates), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('Minimal keeps pinned controls reachable at $size and 200%', (
      tester,
    ) async {
      await pumpM2Home(
        tester,
        skin: AppSkin.minimal,
        size: size,
        textScale: 2,
        locationTitle: 'Budapest – Margitsziget, zenélő szökőkút',
        preferences: m2Preferences(pinMap: true),
      );
      final map = find.byKey(const ValueKey('home-map'));
      final dial = find.byType(AnalogClock);
      final initial = tester.getRect(dial);
      expect(find.byKey(const ValueKey('pinned-map')), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('OFFSET')).dy,
        greaterThan(tester.getBottomLeft(find.text('LOCAL TIME')).dy),
      );
      final scroll = tester.getRect(find.byKey(const ValueKey('home-scroll')));
      await tester.dragFrom(
        scroll.topCenter + const Offset(0, 20),
        const Offset(0, -350),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(dial), initial);
      expect(tester.getBottomLeft(map).dy, closeTo(size.height - 16, 1));
      expect(selector.hitTestable(), findsOneWidget);
      expect(find.byTooltip('Manage locations').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('No location shows a waiting clock and scrollable guidance', (
    tester,
  ) async {
    const error =
        'Location permission is unavailable. Choose a saved place or enter coordinates.';
    await pumpM2Home(
      tester,
      skin: AppSkin.minimal,
      size: const Size(320, 568),
      textScale: 2,
      hasLocation: false,
      fixedTime: false,
      error: error,
      preferences: plain.copyWith(pinClock: false),
    );
    expect(find.byType(AnalogClock), findsNothing);
    expect(
      find.bySemanticsLabel('Solar time: waiting for location'),
      findsOneWidget,
    );
    expect(find.text('OFFSET'), findsNothing);
    expect(find.text(error), findsOneWidget);
    await tester.scrollUntilVisible(
      selector,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(selector.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
