// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/main.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/application/clock_controller.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/clock/presentation/skin_text.dart';
import 'package:solar_time/src/features/solar_day/application/solar_day_calculator.dart';
import 'package:solar_time/src/features/solar_day/domain/solar_day.dart';
import 'package:solar_time/src/features/solar_day/presentation/today_page.dart';
import '../../helpers/m2_test_harness.dart';

class _CountingCalculator extends SolarDayCalculator {
  int calls = 0;
  @override
  SolarDayResult calculate(SolarDayInput input) {
    calls++;
    return super.calculate(input);
  }
}

class _DaySpanCalculator extends SolarDayCalculator {
  final Duration span;
  const _DaySpanCalculator(this.span);
  @override
  SolarDayResult calculate(SolarDayInput input) => super.calculate(
    SolarDayInput(
      latitude: input.latitude,
      longitude: input.longitude,
      dayStartUtc: input.dayStartUtc,
      dayEndUtc: input.dayStartUtc.add(span),
    ),
  );
}

void main() {
  Finder label(String value) => find.byWidgetPredicate(
    (widget) => widget is SkinText && widget.text == value,
  );
  Finder containsLabel(String value) => find.byWidgetPredicate(
    (widget) => widget is SkinText && widget.text.contains(value),
  );
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ClockController> clock({
    double latitude = 47.5,
    double longitude = 19.04,
    bool located = true,
    bool fixed = true,
    DateTime Function()? now,
  }) async {
    final store = ClockSessionStore();
    await store.save(
      ClockSession(
        source: LocationSourceType.manual,
        manualLocation:
            located
                ? SavedLocation(
                  name: 'Sample location',
                  latitude: latitude,
                  longitude: longitude,
                )
                : null,
        fixedTimeMode: fixed,
        fixedDateTime: DateTime(2026, 6, 21, 12),
      ),
    );
    final value = ClockController(
      store: store,
      automaticTimers: false,
      now: now,
    );
    await value.initialize();
    return value;
  }

  Widget app(
    ClockController value, {
    AppSkin? skin,
    SolarDayCalculator? calculator,
  }) => MaterialApp(
    theme: ThemeService.getTheme(skin ?? AppSkin.cyberpunk, Brightness.dark),
    home: TodayPage(
      clock: value,
      skin: skin ?? AppSkin.cyberpunk,
      calculator: calculator,
    ),
  );

  testWidgets(
    'Today uses its own readable surfaces and preserves solar clock fields',
    (tester) async {
      final value = await clock();
      addTearDown(value.dispose);
      for (final panels in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getTheme(AppSkin.cyberpunk, Brightness.dark),
            home: TodayPage(
              clock: value,
              skin: AppSkin.cyberpunk,
              readabilityPanels: panels,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<SkinText>(find.byType(SkinText))
              .every((text) => !text.outlined),
          isTrue,
        );
        final surfaces = tester
            .widgetList<Container>(find.byType(Container))
            .where(
              (box) =>
                  box.decoration is BoxDecoration &&
                  (box.decoration as BoxDecoration).color?.a == 248 / 255,
            );
        expect(surfaces.length, greaterThanOrEqualTo(3));
        final solar = value.solarTime!;
        String part(int number) => number.toString().padLeft(2, '0');
        expect(
          label(
            '${part(solar.hour)}:${part(solar.minute)}:${part(solar.second)}',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'Classic and Minimal keep grouped actions and hide map controls with the map',
    (tester) async {
      final value = await clock(located: false);
      addTearDown(value.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      for (final skin in [AppSkin.classic, AppSkin.minimal]) {
        for (final size in [const Size(320, 568), const Size(568, 320)]) {
          tester.view.physicalSize = size;
          final defaults = DisplayPreferences.defaults();
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeService.getTheme(skin, Brightness.dark),
              builder:
                  (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: const TextScaler.linear(2)),
                    child: child!,
                  ),
              home: MyHomePage(
                title: 'Solar Time',
                currentThemeMode: ThemeMode.dark,
                setThemeMode: (_) {},
                selectedSkin: skin,
                setSelectedSkin: (_) {},
                displayPreferences: defaults.copyWith(
                  componentVisibility: {
                    ...defaults.componentVisibility,
                    ClockComponent.locationMap: false,
                  },
                ),
                onDisplayPreferencesChanged: (_) {},
                clockController: value,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final today = tester.getRect(find.byTooltip('Today'));
          final settings = tester.getRect(
            find.byKey(const ValueKey('home-settings')),
          );
          expect(today.top, settings.top);
          expect(today.size, const Size(48, 48));
          expect(settings.size, const Size(48, 48));
          expect(find.byTooltip('Manage locations'), findsNothing);
          expect(find.byTooltip('Recalculate'), findsNothing);
          expect(find.byType(FloatingActionButton), findsNothing);
          expect(tester.takeException(), isNull, reason: '${skin.id} $size');
          await tester.pumpWidget(const SizedBox());
        }
      }
    },
  );

  testWidgets('Today is reachable from home and returning preserves session', (
    tester,
  ) async {
    final value = await clock();
    addTearDown(value.dispose);
    final before = value.activeLocation;
    await tester.pumpWidget(
      MaterialApp(
        home: MyHomePage(
          title: 'Solar Time',
          currentThemeMode: ThemeMode.dark,
          setThemeMode: (_) {},
          selectedSkin: AppSkin.helio,
          setSelectedSkin: (_) {},
          displayPreferences: DisplayPreferences.defaults(),
          onDisplayPreferencesChanged: (_) {},
          clockController: value,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsOneWidget);
    expect(containsLabel('Device time ·'), findsOneWidget);
    expect(label('Fixed time'), findsOneWidget);
    await tester.scrollUntilVisible(
      label('Sunrise'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(label('Sunrise'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(value.activeLocation, before);
    expect(value.isFixedTimeMode, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('missing location and polar states do not invent sunrise times', (
    tester,
  ) async {
    final missing = await clock(located: false);
    await tester.pumpWidget(app(missing));
    await tester.pumpAndSettle();
    expect(containsLabel('Choose a location'), findsOneWidget);
    expect(find.byKey(const ValueKey('solar-day-timeline')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    missing.dispose();
    final polar = await clock(latitude: 89);
    await tester.pumpWidget(app(polar));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      label('Sunrise'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(containsLabel('Polar day'), findsOneWidget);
    expect(label('No event in this day'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
    polar.dispose();
  });

  testWidgets('only location or civil-date changes recalculate events', (
    tester,
  ) async {
    var now = DateTime(2026, 6, 21, 12);
    final value = await clock(fixed: false, now: () => now);
    final calculator = _CountingCalculator();
    await tester.pumpWidget(app(value, calculator: calculator));
    await tester.pumpAndSettle();
    expect(calculator.calls, 1);
    for (var second = 1; second <= 5; second++) {
      now = DateTime(2026, 6, 21, 12, 0, second);
      value.tick();
      await tester.pump();
    }
    expect(calculator.calls, 1);
    now = DateTime(2026, 6, 22, 0);
    value.tick();
    await tester.pump();
    expect(calculator.calls, 2);
    await value.selectLocation(
      LocationSourceType.manual,
      const SavedLocation(
        name: 'Remote sample',
        latitude: -33.87,
        longitude: 151.21,
      ),
    );
    await tester.pump();
    expect(calculator.calls, 3);
    expect(label('Remote sample'), findsOneWidget);
    expect(containsLabel('Device time ·'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    value.dispose();
  });

  testWidgets('fractional and long civil-day spans remain visible', (
    tester,
  ) async {
    final value = await clock();
    for (final span in [
      const Duration(hours: 23),
      const Duration(hours: 25),
      const Duration(hours: 24, minutes: 30),
    ]) {
      await tester.pumpWidget(app(value, calculator: _DaySpanCalculator(span)));
      await tester.pumpAndSettle();
      final notice = containsLabel('This device day spans');
      await tester.scrollUntilVisible(
        notice,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(notice, findsOneWidget);
      expect(
        containsLabel(
          '${span.inHours} h ${span.inMinutes.remainder(60)} min across',
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    }
    value.dispose();
  });

  testWidgets('all skins fit small portrait and landscape with 200% text', (
    tester,
  ) async {
    final value = await clock();
    addTearDown(value.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final skin in ThemeService.availableSkins) {
      for (final size in [const Size(320, 568), const Size(568, 320)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getTheme(skin, Brightness.dark),
            builder:
                (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
            home: TodayPage(clock: value, skin: skin),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${skin.id} $size');
        await tester.scrollUntilVisible(
          label('Times shown in your device time zone'),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          label('Times shown in your device time zone').hitTestable(),
          findsOneWidget,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: '${skin.id} $size scroll',
        );
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}
