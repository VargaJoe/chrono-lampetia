// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/features/clock/presentation/clock_readability.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/clock/presentation/skin_text.dart';
import '../../../helpers/m2_home_fixture.dart';
import '../../../helpers/m2_test_harness.dart';

// Pixel baselines are authored with Flutter on Windows using the bundled fonts.
// Run `flutter test --update-goldens test/features/clock/presentation/responsive_home_test.dart`
// only after reviewing intentional visual changes.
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

  for (final panels in [true, false]) {
    for (final size in [
      const Size(320, 568),
      const Size(568, 320),
      const Size(1280, 800),
    ]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets('all skins reflow at $size, scale $scale, panels $panels', (
          tester,
        ) async {
          for (final skin in m2Skins) {
            await pumpM2Home(
              tester,
              skin: skin,
              size: size,
              textScale: scale,
              preferences: m2Preferences(readabilityPanels: panels),
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '${skin.id}: no layout overflow',
            );
            expect(
              tester.getSize(find.byKey(const ValueKey('home-backdrop'))),
              size,
              reason: skin.id,
            );
            final scroll = find.byKey(const ValueKey('home-scroll'));
            final clock = tester.getRect(
              find.byKey(const ValueKey('clock-column')),
            );
            expect(clock.left, greaterThanOrEqualTo(0), reason: skin.id);
            expect(clock.right, lessThanOrEqualTo(size.width), reason: skin.id);
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('location-selector')),
              150,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('location-selector')).hitTestable(),
              findsOneWidget,
              reason: skin.id,
            );
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('location-actions')),
              150,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(
              find
                  .widgetWithIcon(HelioGlassFab, Icons.location_on)
                  .hitTestable(),
              findsOneWidget,
              reason: skin.id,
            );
            expect(scroll, findsOneWidget);
            expect(
              tester.takeException(),
              isNull,
              reason: '${skin.id}: scroll keeps controls reachable',
            );
            // Force disposal between skins, so no transition interpolates a golden.
            await tester.pumpWidget(const SizedBox());
          }
        });
      }
    }
  }

  testWidgets(
    'empty location fills the viewport and long notices reflow at text scale two',
    (tester) async {
      for (final size in [
        const Size(320, 568),
        const Size(568, 320),
        const Size(1280, 800),
      ]) {
        await pumpM2Home(
          tester,
          size: size,
          textScale: 2,
          hasLocation: false,
          locationTitle:
              'Budapest – Margitsziget, zenélő szökőkút melletti találkozópont',
          error:
              'Location permission is unavailable. Choose a saved place or enter coordinates to calculate solar time.',
        );
        expect(find.byType(AnalogClock), findsNothing);
        expect(
          tester
              .widget<HelioDigitalSolar>(find.byType(HelioDigitalSolar))
              .loading,
          isTrue,
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('home-backdrop'))),
          size,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('location-selector')),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('location-selector')).hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
  testWidgets('short landscape keeps the pinned analog clock in the viewport', (
    tester,
  ) async {
    for (final sample in [
      (const Size(640, 360), 1.0),
      (const Size(568, 320), 2.0),
    ]) {
      for (final skin in m2Skins) {
        await pumpM2Home(
          tester,
          skin: skin,
          size: sample.$1,
          textScale: sample.$2,
        );
        final digits = tester.getRect(
          find.byKey(const ValueKey('primary-clock')),
        );
        expect(digits.top, greaterThanOrEqualTo(0), reason: skin.id);
        expect(
          digits.bottom,
          lessThanOrEqualTo(sample.$1.height),
          reason: '${skin.id}: the primary clock remains visible',
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
  testWidgets('landscape and desktop place panels beside the clock', (
    tester,
  ) async {
    for (final size in [const Size(640, 360), const Size(1280, 800)]) {
      await pumpM2Home(tester, size: size);
      final clock = tester.getRect(find.byKey(const ValueKey('clock-column')));
      final location = tester.getRect(
        find.byKey(const ValueKey('location-panel')),
      );
      expect(location.left, greaterThan(clock.right));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'hidden map keeps the selector and its manage action, with no map buttons',
    (tester) async {
      String? selected;
      var opened = 0;
      var refreshed = 0;
      await pumpM2Home(
        tester,
        size: const Size(1280, 800),
        preferences: m2Preferences(showMap: false),
        onLocationChanged: (value) => selected = value,
        onLocationSettings: () => opened++,
        onRefresh: () => refreshed++,
      );
      expect(find.byKey(const ValueKey('home-map')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('location-selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('GPS').last);
      await tester.pumpAndSettle();
      expect(selected, 'gps');
      expect(find.byKey(const ValueKey('location-actions')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('location-selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manage locations…'));
      await tester.pumpAndSettle();
      for (final fab in tester.widgetList<HelioGlassFab>(
        find.byType(HelioGlassFab),
      )) {
        expect(tester.getSize(find.byWidget(fab)), const Size(48, 48));
      }
      expect(opened, 1);
      expect(refreshed, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'selector visibility and loading are independent of map visibility',
    (tester) async {
      var calls = 0;
      await pumpM2Home(
        tester,
        preferences: m2Preferences(showSelector: false),
        loading: true,
        onRefresh: () => calls++,
      );
      expect(find.byKey(const ValueKey('location-selector')), findsNothing);
      expect(find.byKey(const ValueKey('home-map')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('location-actions')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      final refresh =
          tester.widgetList<HelioGlassFab>(find.byType(HelioGlassFab)).last;
      expect(refresh.onPressed, isNull);
      expect(calls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('fixed clock remains static while the viewport is scrolled', (
    tester,
  ) async {
    await pumpM2Home(tester, textScale: 2);
    final analog = tester.widget<AnalogClock>(find.byType(AnalogClock));
    final digital = tester.widget<HelioDigitalSolar>(
      find.byType(HelioDigitalSolar),
    );
    expect(analog.running, isFalse);
    await tester.pump(const Duration(minutes: 1));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('location-actions')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<HelioDigitalSolar>(find.byType(HelioDigitalSolar))
          .solarTime,
      digital.solarTime,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('atmosphere keeps scenery visible and readouts are spoken once', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpM2Home(
      tester,
      preferences: m2Preferences(readabilityPanels: false),
    );
    for (final key in ['clock-readout', 'location-panel']) {
      final box = tester.widget<Container>(find.byKey(ValueKey(key)));
      expect((box.decoration! as BoxDecoration).color!.a, 0);
    }
    final outlined = tester.widgetList<SkinText>(find.byType(SkinText));
    expect(outlined, isNotEmpty);
    final home = tester.widget<ClockHomeView>(find.byType(ClockHomeView));
    final outlines =
        ThemeService.getEffects(home.skin)?.outlinedReadouts ?? true;
    expect(outlined.every((text) => text.outlined == outlines), isTrue);
    expect(find.bySemanticsLabel('SOLAR TIME'), findsOneWidget);
    expect(
      tester.widget<AnalogClock>(find.byType(AnalogClock)).smoothSeconds,
      isFalse,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  for (final skin in m2Skins) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '${skin.id} ${brightness.name} has readable text across all four atmospheres',
        (tester) async {
          for (final hour in [0, 6, 12, 18]) {
            await pumpM2Home(
              tester,
              skin: skin,
              brightness: brightness,
              solarTime: DateTime.utc(2026, 10, 23, hour, 30),
              size: const Size(1280, 800),
            );
            final box = tester.widget<Container>(
              find.byKey(const ValueKey('clock-readout')),
            );
            final surface = (box.decoration! as BoxDecoration).color!;
            expect(
              surface.a,
              1,
              reason: 'Atmosphere must not alter text contrast',
            );
            final palette = ClockReadability(
              ThemeService.getTheme(skin, brightness).colorScheme,
            );
            for (final foreground in [
              palette.foreground,
              palette.accent,
              palette.error,
            ]) {
              expect(
                _contrast(foreground, surface),
                greaterThanOrEqualTo(4.5),
                reason: '${skin.id} ${brightness.name} hour $hour',
              );
            }
            final text = find.descendant(
              of: find.byKey(const ValueKey('clock-readout')),
              matching: find.byType(Text),
            );
            for (final widget in tester.widgetList<Text>(text)) {
              if (widget.style?.color case final color?) {
                expect(
                  _contrast(color, surface),
                  greaterThanOrEqualTo(4.5),
                  reason: widget.data,
                );
              }
            }
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          }
        },
      );
    }
  }

  for (final panels in [true, false]) {
    for (var index = 0; index < m2Skins.length; index++) {
      final skin = m2Skins[index];
      for (final brightness in [Brightness.light, Brightness.dark]) {
        final hour =
            brightness == Brightness.light
                ? [0, 6, 12, 18, 10][index]
                : [12, 18, 0, 6, 22][index];
        testWidgets(
          'golden ${skin.id} ${brightness.name} hour $hour panels $panels',
          (tester) async {
            await pumpM2Home(
              tester,
              skin: skin,
              brightness: brightness,
              solarTime: DateTime.utc(2026, 10, 23, hour, hour == 18 ? 30 : 0),
              preferences: m2Preferences(
                showMap: false,
                readabilityPanels: panels,
              ),
            );
            expect(tester.takeException(), isNull);
            await expectLater(
              find.byKey(const ValueKey('m2-capture')),
              matchesGoldenFile(
                '../../../goldens/m2/${panels ? '' : 'atmosphere_'}${skin.id}_${brightness.name}_${hour.toString().padLeft(2, '0')}h.png',
              ),
            );
          },
        );
      }
    }
  }
}

double _contrast(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  return a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
}
