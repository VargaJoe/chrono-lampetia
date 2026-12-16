// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/main.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/application/clock_controller.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import '../test/helpers/m2_test_harness.dart';

// Opt-in full-home evidence exporter; never writes during the normal test suite.
// Use EVIDENCE_LABEL=before when running this fixture on the documented M1 tree.
void main() {
  const label = String.fromEnvironment('EVIDENCE_LABEL', defaultValue: 'after');
  if (!{'before', 'after'}.contains(label)) {
    throw ArgumentError('EVIDENCE_LABEL must be before or after');
  }
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });
  for (final skin in [
    AppSkin.helio,
    AppSkin.natureRetreat,
    AppSkin.metropolis,
    AppSkin.cyberpunk,
  ]) {
    for (final size in [
      const Size(390, 844),
      if (skin == AppSkin.helio) const Size(640, 360),
    ]) {
      testWidgets('$label ${skin.id} $size', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        // This opt-in tool runs under flutter test, outside the default suite.
        // ignore: invalid_use_of_visible_for_testing_member
        SharedPreferences.setMockInitialValues({});
        final store = ClockSessionStore();
        await store.save(
          ClockSession(
            source: LocationSourceType.manual,
            manualLocation: const SavedLocation(
              name: 'Budapest',
              latitude: 47.4979,
              longitude: 19.0402,
            ),
            fixedTimeMode: true,
            fixedDateTime: DateTime(2026, 10, 23, 0, 0, 0),
          ),
        );
        final clock = ClockController(store: store, automaticTimers: false);
        await clock.initialize();
        final defaults = DisplayPreferences.defaults();
        final prefs = defaults.copyWith(
          componentVisibility: {
            ...defaults.componentVisibility,
            ClockComponent.locationMap: false,
          },
        );
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('capture'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeService.getTheme(skin, Brightness.light),
              home: MyHomePage(
                title: 'Solar Time',
                setThemeMode: (_) {},
                currentThemeMode: ThemeMode.light,
                selectedSkin: skin,
                setSelectedSkin: (_) {},
                displayPreferences: prefs,
                onDisplayPreferencesChanged: (_) {},
                clockController: clock,
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 900));
        });
        await tester.pump(const Duration(seconds: 1));
        await waitForM2ClockAssets(tester);
        final error = tester.takeException();
        expect(error, isNull);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('capture')),
        );
        final png = await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          return (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List();
        });
        final name =
            '${label}_${skin.id}_light_night_${size.width.toInt()}x${size.height.toInt()}.png';
        await tester.runAsync(
          () => File('docs/images/m2/$name').writeAsBytes(png!),
        );
        await tester.pumpWidget(const SizedBox());
        clock.dispose();
      });
    }
  }
}
