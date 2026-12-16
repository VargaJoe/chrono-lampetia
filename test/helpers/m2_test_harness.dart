// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';

/// The same bundled families the application uses; do not bless Ahem goldens.
Future<void> loadM2Fonts() async {
  const families = {
    'ChronoNeon': ['assets/fonts/ChronoNeon.ttf'],
    'Fraunces': ['assets/fonts/Fraunces-VF.ttf'],
    'Figtree': [
      'assets/fonts/Figtree-Regular.ttf',
      'assets/fonts/Figtree-Medium.ttf',
    ],
    'IBMPlexMono': [
      'assets/fonts/IBMPlexMono-Regular.ttf',
      'assets/fonts/IBMPlexMono-Medium.ttf',
    ],
    'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
  };
  for (final family in families.entries) {
    final loader = FontLoader(family.key);
    for (final asset in family.value) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}

/// Image codec callbacks are native futures: pumpAndSettle alone can finish
/// before the analog painter receives its declared bezel and hand assets.
Future<void> waitForM2ClockAssets(WidgetTester tester) async {
  bool ready() {
    for (final element in find.byType(AnalogClock).evaluate()) {
      final analog = element.widget as AnalogClock;
      final paints = find.descendant(
        of: find.byWidget(analog),
        matching: find.byType(CustomPaint),
      );
      final painter =
          tester
              .widgetList<CustomPaint>(paints)
              .map((paint) => paint.painter)
              .whereType<ClockPainter>()
              .single;
      final components = analog.components;
      if (analog.clockFaceImage != null && painter.clockFaceImage == null) {
        return false;
      }
      if (components == null) continue;
      for (final pair in [
        (components.bezelImage, painter.bezelImage),
        (components.hourHandImage, painter.hourHandImage),
        (components.minuteHandImage, painter.minuteHandImage),
        (components.secondHandImage, painter.secondHandImage),
        (components.centerHubImage, painter.centerHubImage),
        (components.tickImage, painter.tickImage),
        (components.overlayImage, painter.overlayImage),
      ]) {
        if (pair.$1 != null && pair.$2 == null) return false;
      }
    }
    return true;
  }

  for (var attempt = 0; attempt < 100 && !ready(); attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(
    ready(),
    isTrue,
    reason:
        'Every declared clock asset must be decoded; a painted fallback is not an asset golden.',
  );
}
