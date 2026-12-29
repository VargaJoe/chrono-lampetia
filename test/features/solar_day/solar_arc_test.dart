// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/features/solar_day/application/solar_day_calculator.dart';
import 'package:solar_time/src/features/solar_day/domain/solar_arc.dart';
import 'package:solar_time/src/features/solar_day/domain/solar_day.dart';

void main() {
  SolarArc budapest(DateTime instant) =>
      SolarDayCalculator.arcAt(instant, latitude: 47.5, longitude: 19.04);

  for (final month in [3, 6, 12]) {
    test(
      'Budapest month $month agrees with Today at rise, transit and set',
      () {
        final start = DateTime.utc(2026, month, 21);
        final day = const SolarDayCalculator().calculate(
          SolarDayInput(
            latitude: 47.5,
            longitude: 19.04,
            dayStartUtc: start,
            dayEndUtc: start.add(const Duration(days: 1)),
          ),
        );
        const step = Duration(seconds: 1);
        final rise = day.sunrisesUtc.single;
        final noon = day.solarNoonsUtc.single;
        final set = day.sunsetsUtc.single;
        expect(budapest(rise.subtract(step)).visible, isFalse);
        expect(budapest(rise.add(step)).visible, isTrue);
        expect(budapest(rise).hourAngle, closeTo(-budapest(rise).limit, 1e-6));
        expect(budapest(noon).hourAngle, closeTo(0, 1e-6));
        expect(budapest(noon.toLocal()).hourAngle, budapest(noon).hourAngle);
        expect(budapest(set).hourAngle, closeTo(budapest(set).limit, 1e-6));
        expect(budapest(set.subtract(step)).visible, isTrue);
        expect(budapest(set.add(step)).visible, isFalse);
      },
    );
  }

  test('longitude moves the sun, latitude and date change the path', () {
    final t = DateTime.utc(2026, 6, 21, 10);
    final west = SolarDayCalculator.arcAt(t, latitude: 47.5, longitude: -30);
    final east = SolarDayCalculator.arcAt(t, latitude: 47.5, longitude: 30);
    final south = SolarDayCalculator.arcAt(t, latitude: -47.5, longitude: 30);
    expect(east.hourAngle - west.hourAngle, closeTo(math.pi / 3, 1e-8));
    expect(east.altitudeSine(0), greaterThan(south.altitudeSine(0)));
    expect(
      budapest(t).limit,
      greaterThan(budapest(DateTime.utc(2026, 12, 21, 10)).limit),
    );
  });

  test(
    'midnight sun and polar night have finite limits in both hemispheres',
    () {
      for (final latitude in [70.0, 90.0, -70.0, -90.0]) {
        final summer = SolarDayCalculator.arcAt(
          DateTime.utc(2026, latitude > 0 ? 6 : 12, 21),
          latitude: latitude,
          longitude: 0,
        );
        final winter = SolarDayCalculator.arcAt(
          DateTime.utc(2026, latitude > 0 ? 12 : 6, 21, 12),
          latitude: latitude,
          longitude: 0,
        );
        expect(summer.limit, math.pi);
        expect(summer.visible, isTrue);
        expect(winter.limit, 0);
        expect(winter.visible, isFalse);
      }
    },
  );

  test(
    'preview slider gives apparent noon without a second longitude shift',
    () {
      expect(
        SolarDayCalculator.previewArc(DateTime.utc(2026, 6, 21, 12)).hourAngle,
        0,
      );
      expect(
        SolarDayCalculator.previewArc(DateTime.utc(2026, 6, 21)).visible,
        isFalse,
      );
    },
  );
}
