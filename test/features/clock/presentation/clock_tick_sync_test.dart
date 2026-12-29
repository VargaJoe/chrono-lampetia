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
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';

String _clockText(DateTime time) => time.toIso8601String().substring(11, 19);

void _expectDigits(WidgetTester tester, DateTime time) {
  final overlay = find.byType(HelioDigitalSolar);
  if (overlay.evaluate().isNotEmpty) {
    expect(
      _clockText(tester.widget<HelioDigitalSolar>(overlay).solarTime!),
      _clockText(time),
    );
  } else {
    expect(
      find.bySemanticsLabel('Solar time ${_clockText(time)}'),
      findsOneWidget,
    );
  }
}

ClockPainter _paintedClock(WidgetTester tester) =>
    tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(AnalogClock),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((paint) => paint.painter)
        .whereType<ClockPainter>()
        .single;

DisplayPreferences _preferences({bool smooth = false, bool analog = true}) =>
    DisplayPreferences.defaults().copyWith(
      smoothSecondHand: smooth,
      componentVisibility: {
        for (final component in ClockComponent.values)
          component:
              component == ClockComponent.digitalClock ||
              (analog && component == ClockComponent.analogClock),
      },
    );

Widget _home(
  ClockController clock,
  AppSkin skin,
  DisplayPreferences preferences,
) => MaterialApp(
  theme: ThemeService.getTheme(skin, Brightness.light),
  home: MyHomePage(
    title: 'Clock synchronization',
    currentThemeMode: ThemeMode.light,
    setThemeMode: (_) {},
    selectedSkin: skin,
    setSelectedSkin: (_) {},
    displayPreferences: preferences,
    onDisplayPreferencesChanged: (_) {},
    clockController: clock,
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final skin in [AppSkin.helio, AppSkin.minimal]) {
    for (final smooth in [false, true]) {
      testWidgets(
        '${skin.id}: analog and digital share each second, smooth=$smooth',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var now = DateTime.utc(2026, 11, 18, 10, 0, 0, 900);
          final store = ClockSessionStore();
          await store.save(
            ClockSession(
              source: LocationSourceType.manual,
              manualLocation: const SavedLocation(
                latitude: 47.5,
                longitude: 19.04,
              ),
              fixedDateTime: now,
            ),
          );
          final clock = ClockController(
            store: store,
            now: () => now,
            automaticTimers: false,
          );
          await clock.initialize();
          now = now.add(Duration(seconds: 59 - clock.solarTime!.second));
          clock.tick();
          final anchor = now;
          final initial = clock.solarTime!;
          await tester.pumpWidget(
            _home(clock, skin, _preferences(smooth: smooth)),
          );
          await tester.pump();

          // The controller sample is intentionally 900 ms into its solar second.
          // A separate analog ticker can cross a minute before the next sample.
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 180)),
          );
          await tester.pump(const Duration(milliseconds: 16));
          var painted = _paintedClock(tester).time;
          expect(painted.isAfter(initial), isTrue);
          if (!smooth) expect(painted.millisecond, 0);
          _expectDigits(tester, painted);

          // An incoming sample can be less than 500 ms behind the continuously
          // painted clock while lying on the other side of a second boundary.
          now = anchor.add(const Duration(milliseconds: 90));
          clock.tick();
          await tester.pump();
          painted = _paintedClock(tester).time;
          _expectDigits(tester, painted);
          expect(tester.takeException(), isNull);

          // A larger committed correction updates both displays in the same frame.
          now = anchor.add(const Duration(seconds: 3));
          clock.tick();
          await tester.pump();
          painted = _paintedClock(tester).time;
          expect(_clockText(painted), _clockText(clock.solarTime!));
          _expectDigits(tester, painted);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          clock.dispose();
        },
      );
    }

    testWidgets(
      '${skin.id}: hiding analog uses the current controller sample',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var now = DateTime.utc(2026, 11, 18, 12);
        final store = ClockSessionStore();
        await store.save(
          ClockSession(
            source: LocationSourceType.manual,
            manualLocation: const SavedLocation(
              latitude: 47.5,
              longitude: 19.04,
            ),
            fixedDateTime: now,
          ),
        );
        final clock = ClockController(
          store: store,
          now: () => now,
          automaticTimers: false,
        );
        await clock.initialize();
        await tester.pumpWidget(_home(clock, skin, _preferences(smooth: true)));
        await tester.pump();
        await tester.pumpWidget(
          _home(clock, skin, _preferences(smooth: true, analog: false)),
        );
        now = now.add(const Duration(seconds: 5));
        clock.tick();
        await tester.pump();
        expect(find.byType(AnalogClock), findsNothing);
        _expectDigits(tester, clock.solarTime!);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        clock.dispose();
      },
    );
  }
}
