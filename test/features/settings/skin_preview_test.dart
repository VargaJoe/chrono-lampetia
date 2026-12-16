// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/skin_preview_page.dart';
import '../../helpers/m2_test_harness.dart';

void main() {
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'displaySettings.v1': '{"selectedSkin":"helio","themeMode":1}',
      'clockSession.v1': 'unchanged-session-sentinel',
    }),
  );

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    DisplayPreferences? initialPreferences,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeService.getTheme(AppSkin.natureRetreat, Brightness.dark),
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
        home: SkinPreviewPage(
          initialSkin: AppSkin.natureRetreat,
          initialBrightness: Brightness.dark,
          initialPreferences: initialPreferences,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'preview starts with selected skin and shared fixed home renderer',
    (tester) async {
      await open(tester);
      final view = tester.widget<ClockHomeView>(find.byType(ClockHomeView));
      expect(view.skin, AppSkin.natureRetreat);
      expect(
        Theme.of(tester.element(find.byType(ClockHomeView))).brightness,
        Brightness.dark,
      );
      expect(view.solarTime, DateTime.utc(2026, 10, 23, 12));
      expect(view.running, isFalse);
      expect(view.fixedTime, isTrue);
      expect(find.byKey(const ValueKey('clock-readout')), findsOneWidget);
      expect(find.byKey(const ValueKey('location-selector')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-map')), findsOneWidget);
      expect(
        tester.widget<AnalogClock>(find.byType(AnalogClock)).running,
        isFalse,
      );
      final before = view.solarTime;
      await tester.pump(const Duration(minutes: 2));
      expect(
        tester.widget<ClockHomeView>(find.byType(ClockHomeView)).solarTime,
        before,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('preview choices preserve supplied and saved preferences', (
    tester,
  ) async {
    final initial = DisplayPreferences.defaults().copyWith(
      selectedClockFace: 'allTicks',
      readabilityPanels: true,
      smoothSecondHand: true,
      componentVisibility: {
        ...DisplayPreferences.defaults().componentVisibility,
        ClockComponent.localTime: false,
      },
    );
    final initialJson = initial.toJson();
    await open(tester, initialPreferences: initial);
    final initialView = tester.widget<ClockHomeView>(
      find.byType(ClockHomeView),
    );
    expect(initialView.preferences.toJson(), initialJson);
    final prefs = await SharedPreferences.getInstance();
    final before = {for (final key in prefs.getKeys()) key: prefs.get(key)};
    await tester.tap(find.byTooltip('Preview settings'));
    await tester.pumpAndSettle();
    for (final entry
        in {
          'Dawn': DateTime.utc(2026, 10, 23, 6),
          'Noon': DateTime.utc(2026, 10, 23, 12),
          'Dusk': DateTime.utc(2026, 10, 23, 18, 30),
          'Night': DateTime.utc(2026, 10, 23),
        }.entries) {
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, entry.key));
      await tester.tap(find.widgetWithText(ChoiceChip, entry.key));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ClockHomeView>(find.byType(ClockHomeView)).solarTime,
        entry.value,
      );
    }
    for (final skin in [AppSkin.helio, AppSkin.metropolis, AppSkin.cyberpunk]) {
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, skin.name));
      await tester.tap(find.widgetWithText(ChoiceChip, skin.name));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ClockHomeView>(find.byType(ClockHomeView)).skin,
        skin,
      );
    }
    await tester.ensureVisible(
      find.widgetWithText(SwitchListTile, 'Dark mode'),
    );
    await tester.tap(find.widgetWithText(SwitchListTile, 'Dark mode'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(ClockHomeView))).brightness,
      Brightness.light,
    );
    await tester.ensureVisible(
      find.widgetWithText(SwitchListTile, 'Readability panels'),
    );
    await tester.tap(find.widgetWithText(SwitchListTile, 'Readability panels'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Hands Only'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Hands Only'));
    await tester.pumpAndSettle();
    final changed = tester.widget<ClockHomeView>(find.byType(ClockHomeView));
    expect(changed.preferences.readabilityPanels, isFalse);
    expect(changed.preferences.selectedClockFace, 'handsOnly');
    expect(changed.preferences.smoothSecondHand, isTrue);
    expect(
      changed.preferences.componentVisibility[ClockComponent.localTime],
      isFalse,
    );
    expect(initial.toJson(), initialJson);
    await tester.ensureVisible(find.text('View preview'));
    await tester.tap(find.text('View preview'));
    await tester.pumpAndSettle();
    expect({for (final key in prefs.getKeys()) key: prefs.get(key)}, before);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'preview comparison controls scroll at landscape text scale two',
    (tester) async {
      await open(tester, size: const Size(568, 320), scale: 2);
      await tester.tap(find.byTooltip('Preview settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Night'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Night'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('View preview'));
      await tester.tap(find.text('View preview'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ClockHomeView>(find.byType(ClockHomeView)).solarTime,
        DateTime.utc(2026, 10, 23),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('compact solar time keeps hours on one line at text scale two', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final config = ThemeService.getSkinConfiguration(AppSkin.helio);
    for (final width in [200.0, 230.0]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeService.getTheme(AppSkin.helio, Brightness.light),
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(2)),
                child: child!,
              ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: HelioDigitalSolar(
                  solarTime: DateTime(2026, 10, 24, 23, 59, 59),
                  loading: false,
                  compact: true,
                  clockTheme: ThemeService.getClockTheme(
                    AppSkin.helio,
                    Brightness.light,
                  ),
                  typography: config.typography,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('23:59'), findsOneWidget);
      expect(find.text('59 s'), findsOneWidget);
      expect(tester.getSize(find.text('23:59')).height, lessThan(70));
      expect(find.bySemanticsLabel('Solar time 23:59:59'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    semantics.dispose();
  });
}
