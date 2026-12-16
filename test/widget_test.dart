// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/main.dart';
import 'package:solar_time/src/features/settings/application/app_settings.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';

void main() {
  testWidgets('AnalogClock renders with the unified clock theme', (
    WidgetTester tester,
  ) async {
    final theme = ClockTheme.defaultForSkin(AppSkin.classic, false);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalogClock(
            time: DateTime(2026, 9, 1, 12, 0),
            clockTheme: theme,
            clockFace: 'quarterTicks',
          ),
        ),
      ),
    );

    expect(find.byType(AnalogClock), findsOneWidget);
  });

  testWidgets('MyApp shows home clock chrome', (WidgetTester tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('hu');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await tester.pumpWidget(
      MyApp(
        initialSettings: AppSettings(
          themeMode: ThemeMode.system,
          skin: AppSkin.helio,
          display: DisplayPreferences.defaults(),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('en'),
    );
    final homeContext = tester.element(find.byType(MyHomePage));
    expect(Localizations.localeOf(homeContext), const Locale('en'));
    expect(MaterialLocalizations.of(homeContext).cancelButtonLabel, 'Cancel');
    expect(find.byType(AnalogClock), findsNothing);
    // Narrow readouts split the placeholder; the accessible loading message
    // remains the same at every viewport and text size.
    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel('Solar time: waiting for location'),
      findsOneWidget,
    );
    semantics.dispose();
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
  });
}
