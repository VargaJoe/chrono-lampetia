// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/clock/presentation/skin_text.dart';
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

  DisplayPreferences prefs(bool analog, bool pinClock, bool pinMap) {
    final base = m2Preferences(
      readabilityPanels: false,
      pinClock: pinClock,
      pinMap: pinMap,
    );
    return base.copyWith(
      componentVisibility: {
        ...base.componentVisibility,
        ClockComponent.analogClock: analog,
      },
    );
  }

  for (final size in [
    const Size(320, 568),
    const Size(568, 320),
    const Size(1280, 800),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('pin combinations fit $size with text scale $scale', (
        tester,
      ) async {
        for (final skin in m2Skins) {
          for (final analog in [true, false]) {
            for (final pinClock in [true, false]) {
              for (final pinMap in [true, false]) {
                final context =
                    '${skin.id} analog=$analog clock=$pinClock map=$pinMap';
                await pumpM2Home(
                  tester,
                  skin: skin,
                  size: size,
                  textScale: scale,
                  preferences: prefs(analog, pinClock, pinMap),
                );
                expect(tester.takeException(), isNull, reason: context);
                expect(
                  tester.getSize(find.byKey(const ValueKey('home-backdrop'))),
                  size,
                );
                expect(find.byType(AppBar), findsNothing);
                Rect? clock;
                Rect? map;
                if (pinClock) {
                  clock = tester.getRect(
                    find.byKey(const ValueKey('primary-clock')),
                  );
                  expect(clock.top, greaterThanOrEqualTo(0), reason: context);
                  expect(
                    clock.bottom,
                    lessThanOrEqualTo(size.height),
                    reason: context,
                  );
                  if (!analog) {
                    final digits = tester.getRect(
                      find.byType(HelioDigitalSolar),
                    );
                    final settings = tester.getRect(
                      find.byKey(const ValueKey('home-settings')),
                    );
                    expect(digits.overlaps(settings), isFalse, reason: context);
                  }
                }
                if (pinMap) {
                  map = tester.getRect(find.byKey(const ValueKey('home-map')));
                  expect(
                    map.bottom,
                    closeTo(size.height - 16, .1),
                    reason: context,
                  );
                }
                await tester.scrollUntilVisible(
                  find.byKey(const ValueKey('location-selector')),
                  150,
                  scrollable: find.byType(Scrollable).first,
                );
                await tester.pumpAndSettle();
                expect(
                  find.byKey(const ValueKey('location-selector')).hitTestable(),
                  findsOneWidget,
                  reason: context,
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
                  reason: context,
                );
                if (clock != null) {
                  expect(
                    tester.getRect(find.byKey(const ValueKey('primary-clock'))),
                    clock,
                    reason: context,
                  );
                }
                if (map != null) {
                  expect(
                    tester.getRect(find.byKey(const ValueKey('home-map'))),
                    map,
                    reason: context,
                  );
                }
                expect(tester.takeException(), isNull, reason: context);
                await tester.pumpWidget(const SizedBox());
              }
            }
          }
        }
      });
    }
  }

  testWidgets('tiny viewports scroll the pinned map and selector together', (
    tester,
  ) async {
    for (final size in [
      const Size(540, 320),
      const Size(480, 280),
      const Size(480, 240),
    ]) {
      for (final analog in [true, false]) {
        await pumpM2Home(
          tester,
          size: size,
          textScale: 2,
          preferences: prefs(analog, true, true),
        );
        final context = '$size analog=$analog';
        expect(
          find.byKey(const ValueKey('pinned-map')),
          findsNothing,
          reason: context,
        );
        final selector = find.byKey(const ValueKey('location-selector'));
        await tester.scrollUntilVisible(
          selector,
          80,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(selector);
        await tester.pumpAndSettle();
        final viewport = tester.getRect(
          find.byKey(const ValueKey('home-scroll')),
        );
        final label = tester.getRect(
          find.descendant(
            of: selector,
            matching: find.text('Budapest – Margitsziget'),
          ),
        );
        expect(label.top, greaterThanOrEqualTo(viewport.top), reason: context);
        expect(
          label.bottom,
          lessThanOrEqualTo(viewport.bottom),
          reason: context,
        );
        expect(selector.hitTestable(), findsOneWidget, reason: context);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('location-actions')),
          80,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.widgetWithIcon(HelioGlassFab, Icons.location_on).hitTestable(),
          findsOneWidget,
          reason: context,
        );
        expect(tester.takeException(), isNull, reason: context);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('meta-only information never sits behind floating Settings', (
    tester,
  ) async {
    for (final analog in [true, false]) {
      for (final error in [
        null,
        'A location error with a long explanation that must remain readable near the top right corner.',
      ]) {
        final base = prefs(analog, true, false);
        await pumpM2Home(
          tester,
          size: const Size(568, 320),
          textScale: 2,
          fixedTime: false,
          error: error,
          preferences: base.copyWith(
            componentVisibility: {
              ...base.componentVisibility,
              ClockComponent.digitalClock: !analog,
              ClockComponent.solarTimeOffset: false,
              ClockComponent.gpsLocation: false,
              ClockComponent.localTime: error == null,
            },
          ),
        );
        final settings = tester.getRect(
          find.byKey(const ValueKey('home-settings')),
        );
        final meta = find.byWidgetPredicate(
          (widget) =>
              widget is SkinText &&
              (widget.text.startsWith('Local ') || widget.text == error),
        );
        expect(meta, findsOneWidget);
        expect(tester.getRect(meta).overlaps(settings), isFalse);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets(
    'unpinned clock and map can scroll while the settings control stays available',
    (tester) async {
      await pumpM2Home(
        tester,
        size: const Size(320, 568),
        textScale: 2,
        preferences: m2Preferences(pinClock: false, pinMap: false),
      );
      final clock = tester.getRect(find.byKey(const ValueKey('clock-column')));
      final settings = tester.getRect(
        find.byKey(const ValueKey('home-settings')),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('location-actions')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey('clock-column'))).top,
        lessThan(clock.top),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('home-settings'))),
        settings,
      );
      expect(
        find.byKey(const ValueKey('home-settings')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'hidden map removes its buttons, leaves one location field and a themed menu',
    (tester) async {
      var managed = 0;
      String? selection;
      await pumpM2Home(
        tester,
        skin: AppSkin.cyberpunk,
        preferences: m2Preferences(
          showMap: false,
          pinMap: true,
          readabilityPanels: false,
        ),
        onLocationSettings: () => managed++,
        onLocationChanged: (value) => selection = value,
      );
      expect(find.byKey(const ValueKey('home-map')), findsNothing);
      expect(find.byKey(const ValueKey('location-actions')), findsNothing);
      expect(find.text('SAVED LOCATION'), findsNothing);
      expect(
        tester
            .widgetList<Text>(find.byType(Text))
            .where((text) => text.data == 'Budapest – Margitsziget'),
        hasLength(1),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('location-selector')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('location-selector')));
      await tester.pumpAndSettle();
      final gps = find.text('GPS').last;
      final material = tester.widget<Material>(
        find.ancestor(of: gps, matching: find.byType(Material)).first,
      );
      expect(material.color!.computeLuminance(), lessThan(.15));
      expect(tester.widget<Text>(gps).style!.color, Colors.white);
      await tester.tap(find.text('Manage locations…'));
      await tester.pumpAndSettle();
      expect(managed, 1);
      expect(selection, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'map and selector pin together while the last information clears them',
    (tester) async {
      for (final size in [const Size(320, 568), const Size(568, 320)]) {
        await pumpM2Home(
          tester,
          size: size,
          textScale: 2,
          locationTitle:
              'A long selected location name that needs an accessible full label',
          error: 'A long notice. ' * 20,
          preferences: prefs(true, true, true),
        );
        final selector = tester.getRect(
          find.byKey(const ValueKey('location-selector')),
        );
        final map = tester.getRect(find.byKey(const ValueKey('home-map')));
        final panel = tester.getRect(
          find.byKey(const ValueKey('location-panel')),
        );
        final scroll = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byKey(const ValueKey('home-scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byKey(const ValueKey('location-selector'))),
          selector,
        );
        expect(tester.getRect(find.byKey(const ValueKey('home-map'))), map);
        expect(
          tester.getRect(find.byKey(const ValueKey('clock-readout'))).bottom,
          lessThanOrEqualTo(panel.top - 12),
        );
        expect(selector.bottom, lessThanOrEqualTo(map.top));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'short unpinned content rests at bottom and selectors survive a hidden map',
    (tester) async {
      for (final size in [const Size(320, 568), const Size(568, 320)]) {
        for (final pinClock in [true, false]) {
          for (final analog in [true, false]) {
            final base = prefs(analog, pinClock, false);
            await pumpM2Home(
              tester,
              size: size,
              textScale: 2,
              fixedTime: false,
              preferences: base.copyWith(
                componentVisibility: {
                  ...base.componentVisibility,
                  ClockComponent.analogClock: false,
                  ClockComponent.digitalClock: false,
                  ClockComponent.solarTimeOffset: false,
                  ClockComponent.localTime: false,
                  ClockComponent.gpsLocation: false,
                },
              ),
            );
            expect(
              tester.getRect(find.byKey(const ValueKey('home-map'))).bottom,
              closeTo(size.height - 16, .1),
            );
            await tester.pumpWidget(const SizedBox());
            await pumpM2Home(
              tester,
              size: size,
              textScale: 2,
              preferences: base.copyWith(
                componentVisibility: {
                  ...base.componentVisibility,
                  ClockComponent.locationMap: false,
                },
              ),
            );
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('location-selector')),
              150,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('home-map')), findsNothing);
            expect(
              find.byKey(const ValueKey('location-actions')),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('location-selector')).hitTestable(),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          }
        }
      }
    },
  );

  testWidgets(
    'Today and Settings share the top group with large touch targets',
    (tester) async {
      await pumpM2Home(tester, size: const Size(320, 568), textScale: 2);
      final today = tester.getRect(find.byTooltip('Today'));
      final settings = tester.getRect(
        find.byKey(const ValueKey('home-settings')),
      );
      expect(today.top, settings.top);
      expect(today.right + 8, settings.left);
      expect(today.size, const Size(48, 48));
      expect(settings.size, const Size(48, 48));
      expect(
        tester.getRect(find.byKey(const ValueKey('primary-clock'))).top,
        greaterThan(today.bottom),
      );
    },
  );

  for (final sample in [
    (AppSkin.cyberpunk, const Size(320, 568), true, 1.0),
    (AppSkin.classic, const Size(390, 844), true, 1.0),
    (AppSkin.natureRetreat, const Size(568, 320), false, 2.0),
  ]) {
    testWidgets('golden both pins ${sample.$1.id} analog ${sample.$3}', (
      tester,
    ) async {
      await pumpM2Home(
        tester,
        skin: sample.$1,
        brightness: Brightness.dark,
        size: sample.$2,
        textScale: sample.$4,
        preferences: prefs(sample.$3, true, true),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(const ValueKey('m2-capture')),
        matchesGoldenFile(
          '../../../goldens/m2/pinned_${sample.$1.id}_${sample.$3 ? 'analog' : 'digital'}.png',
        ),
      );
    });
  }
}
