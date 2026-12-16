// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/features/clock/application/clock_display_time.dart';

void main() {
  for (final smooth in [false, true]) {
    test('shared display crosses midnight once, smooth=$smooth', () {
      var wall = DateTime.utc(2026, 11, 18);
      final initial = DateTime.utc(2026, 11, 18, 23, 59, 59, 900);
      final display = ClockDisplayTime(initial, now: () => wall);
      addTearDown(display.dispose);
      display.synchronize(initial, running: true, smooth: smooth);
      wall = wall.add(const Duration(milliseconds: 180));
      display.advance();
      final crossed = display.value;
      expect(crossed.day, 19);
      expect(crossed.hour, 0);
      expect(crossed.second, 0);
      expect(crossed.isUtc, isTrue);
      expect(crossed.millisecond, smooth ? 80 : 0);

      display.synchronize(
        initial.add(const Duration(milliseconds: 90)),
        running: true,
        smooth: smooth,
      );
      expect(display.value, crossed);
      display.synchronize(
        initial.add(const Duration(minutes: 3)),
        running: true,
        smooth: smooth,
      );
      expect(display.value.minute, 2);
      expect(display.value.second, 59);
    });
  }

  test('fixed time freezes; resume and motion changes keep the same clock', () {
    var wall = DateTime.utc(2026, 11, 18);
    final time = DateTime.utc(2026, 11, 18, 10, 10, 37, 750);
    final display = ClockDisplayTime(time, now: () => wall);
    addTearDown(display.dispose);
    display.synchronize(time, running: false, smooth: true);
    wall = wall.add(const Duration(days: 1));
    display.advance();
    expect(display.value, time);
    display.synchronize(time, running: true, smooth: true);
    wall = wall.add(const Duration(milliseconds: 400));
    display.advance();
    expect(display.value.second, 38);
    expect(display.value.millisecond, 150);
    display.synchronize(time, running: true, smooth: false);
    expect(display.value.second, 38);
    expect(display.value.millisecond, 0);
    display.synchronize(time, running: true, smooth: true);
    expect(display.value.millisecond, 150);
  });
}
