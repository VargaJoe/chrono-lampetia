// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/solar_day/domain/solar_arc.dart';
import 'm2_test_harness.dart';

final m2Skins = [
  AppSkin.helio,
  AppSkin.natureRetreat,
  AppSkin.metropolis,
  AppSkin.cyberpunk,
  AppSkin.classic,
];

DisplayPreferences m2Preferences({
  bool showMap = true,
  bool showSelector = true,
  bool readabilityPanels = true,
  bool pinClock = true,
  bool pinMap = false,
}) {
  final defaults = DisplayPreferences.defaults();
  return defaults.copyWith(
    readabilityPanels: readabilityPanels,
    pinClock: pinClock,
    pinMap: pinMap,
    componentVisibility: {
      ...defaults.componentVisibility,
      ClockComponent.locationMap: showMap,
      ClockComponent.locationSelector: showSelector,
    },
  );
}

Future<void> pumpM2Home(
  WidgetTester tester, {
  AppSkin skin = AppSkin.helio,
  Brightness brightness = Brightness.light,
  Size size = const Size(390, 844),
  double textScale = 1,
  DateTime? solarTime,
  SolarArc? solarArc,
  DateTime? localTime,
  DisplayPreferences? preferences,
  bool loading = false,
  bool hasLocation = true,
  bool fixedTime = true,
  String? error,
  String locationTitle = 'Budapest – Margitsziget',
  ValueChanged<String?>? onLocationChanged,
  VoidCallback? onLocationSettings,
  VoidCallback? onRefresh,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final time = solarTime ?? DateTime.utc(2026, 10, 23, 12, 34, 56);
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('m2-capture'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeService.getTheme(skin, brightness),
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
        home: ClockHomeView(
          skin: skin,
          preferences: preferences ?? m2Preferences(),
          solarArc: hasLocation ? solarArc : null,
          solarTime: hasLocation ? time : null,
          localTime: localTime ?? DateTime(2026, 10, 23, 12, 0, 0),
          coords: hasLocation ? '47.50°N   19.04°E' : null,
          offset: hasLocation ? '+00:34:56' : null,
          error: error,
          locationTitle: locationTitle,
          sourceLabel: 'SAVED LOCATION',
          dropdownItems: [
            DropdownMenuItem(value: 'budapest', child: Text(locationTitle)),
            DropdownMenuItem(value: 'gps', child: Text('GPS')),
          ],
          dropdownValue: 'budapest',
          onLocationChanged: onLocationChanged ?? (_) {},
          onSettings: () {},
          onToday: () {},
          onLocationSettings: onLocationSettings ?? () {},
          onRefresh: onRefresh ?? () {},
          map: const ColoredBox(
            color: Color(0xFFCBD3C6),
            child: Center(child: Text('Offline map fixture')),
          ),
          fixedTime: fixedTime,
          running: false,
          loading: loading,
        ),
      ),
    ),
  );
  // Decode the actual atmosphere assets before comparing pixels. No tile server.
  await tester.runAsync(() async {
    final context = tester.element(find.byType(ClockHomeView));
    for (final path
        in (ThemeService.getSkinConfiguration(skin).atmosphere ??
                <String, String>{})
            .values
            .toSet()) {
      await precacheImage(AssetImage(path), context);
    }
  });
  await waitForM2ClockAssets(tester);
  if (loading) {
    await tester.pump(const Duration(seconds: 1));
  } else {
    await tester.pumpAndSettle();
  }
}
