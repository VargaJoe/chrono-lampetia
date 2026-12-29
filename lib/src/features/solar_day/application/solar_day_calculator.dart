// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;

import 'package:solar_time/src/features/solar_day/domain/solar_arc.dart';
import 'package:solar_time/src/features/solar_day/domain/solar_day.dart';

/// NOAA/Meeus solar position with numerical rise, set, and transit searches.
///
/// Sources: https://gml.noaa.gov/grad/solcalc/calcdetails.html and the orbital
/// coefficients in https://gml.noaa.gov/grad/solcalc/main.js. The geometric
/// solar-center altitude threshold is -0.833 degrees (standard apparent
/// sunrise/sunset, including typical refraction and solar semidiameter).
///
/// This assumes a level sea horizon, with no terrain, observer-height, weather,
/// or unusual-refraction corrections. Numerical precision is finer than the
/// physical model's accuracy: roughly minutes, with larger polar uncertainty.
/// UTC approximates UT1; these estimates are intended for present-day use.
class SolarDayCalculator {
  const SolarDayCalculator();

  static const _secondsPerDay = 86400.0;
  static const _scanSeconds = 300.0;
  static const _rootPrecisionSeconds = 0.0001;

  /// Use the civil instant, never a clock reading already shifted to solar time.
  static SolarArc arcAt(
    DateTime instant, {
    required double latitude,
    required double longitude,
  }) {
    final state = _positionAt(
      instant.microsecondsSinceEpoch / Duration.microsecondsPerDay,
      longitude,
    );
    return SolarArc(
      latitude: _radians(latitude),
      declination: state.declination,
      hourAngle: _radians((state.hourAngle + 180) % 360 - 180),
    );
  }

  /// The preview slider already specifies the apparent solar hour in Budapest.
  static SolarArc previewArc(DateTime solarTime) {
    final state = _positionAt(
      solarTime.microsecondsSinceEpoch / Duration.microsecondsPerDay,
      0,
    );
    final hours =
        solarTime.hour + solarTime.minute / 60 + solarTime.second / 3600;
    return SolarArc(
      latitude: _radians(47.5),
      declination: state.declination,
      hourAngle: _radians((hours - 12) * 15),
    );
  }

  SolarDayResult calculate(SolarDayInput input) {
    final length = input.windowDuration.inMicroseconds / 1000000.0;
    final latitude = _radians(input.latitude);

    // Work with sine altitude to avoid asin's ill conditioning at the zenith.
    double height(double second) {
      final state = _position(input, second);
      return math.sin(latitude) * math.sin(state.declination) +
          math.cos(latitude) *
              math.cos(state.declination) *
              math.cos(_radians(state.hourAngle % 360)) -
          SolarArc.horizonSine;
    }

    double slope(double second) => height(second + 1) - height(second - 1);

    // Include altitude extrema in the brackets: simple fixed-interval sign
    // sampling alone can miss a very short day/night near a polar transition.
    final brackets = <double>[0];
    var previousSecond = 0.0;
    var previousSlope = slope(0);
    while (previousSecond < length) {
      final second = math.min(previousSecond + _scanSeconds, length);
      final nextSlope = slope(second);
      if (previousSlope * nextSlope < 0) {
        brackets.add(_root(slope, previousSecond, second));
      }
      brackets.add(second);
      previousSecond = second;
      previousSlope = nextSlope;
    }
    brackets.sort();

    final rises = <DateTime>[];
    final sets = <DateTime>[];
    final intervals = <SolarDaylightInterval>[];
    DateTime? daylightStart = height(0) > 0 ? input.dayStartUtc : null;

    for (var i = 1; i < brackets.length; i++) {
      final left = brackets[i - 1];
      final right = brackets[i];
      final leftHeight = height(left);
      final rightHeight = height(right);
      if ((leftHeight <= 0 && rightHeight > 0) ||
          (leftHeight > 0 && rightHeight <= 0)) {
        final second = _root(height, left, right);
        final event = _instant(input, second);
        final rising = rightHeight > leftHeight;
        if (rising) {
          if (event.isBefore(input.dayEndUtc)) rises.add(event);
          daylightStart = event;
        } else {
          if (event.isBefore(input.dayEndUtc)) sets.add(event);
          if (daylightStart != null && event.isAfter(daylightStart)) {
            intervals.add(
              SolarDaylightInterval(startUtc: daylightStart, endUtc: event),
            );
          }
          daylightStart = null;
        }
      }
    }
    if (daylightStart != null && daylightStart.isBefore(input.dayEndUtc)) {
      intervals.add(
        SolarDaylightInterval(startUtc: daylightStart, endUtc: input.dayEndUtc),
      );
    }

    final noons = <DateTime>[];
    final firstAngle = _position(input, 0).hourAngle;
    final lastAngle = _position(input, length).hourAngle;
    // Hour angle stays unwrapped across UTC midnight and the date line. Every
    // multiple of 360 is an upper meridian transit; 180 is a lower transit.
    for (var turn = (firstAngle / 360).ceil(); turn * 360 < lastAngle; turn++) {
      final target = turn * 360.0;
      final second = _root(
        (second) => _position(input, second).hourAngle - target,
        0,
        length,
      );
      final instant = _instant(input, second);
      if (instant.isBefore(input.dayEndUtc)) noons.add(instant);
    }

    final SolarDayCondition condition;
    if (rises.isEmpty && sets.isEmpty) {
      condition =
          intervals.isEmpty
              ? SolarDayCondition.polarNight
              : SolarDayCondition.polarDay;
    } else if (rises.length == 1 &&
        sets.length == 1 &&
        noons.length == 1 &&
        rises.single.isBefore(noons.single) &&
        noons.single.isBefore(sets.single)) {
      condition = SolarDayCondition.normal;
    } else {
      condition = SolarDayCondition.partial;
    }

    return SolarDayResult(
      input: input,
      sunrisesUtc: rises,
      solarNoonsUtc: noons,
      sunsetsUtc: sets,
      daylightIntervals: intervals,
      condition: condition,
    );
  }

  static DateTime _instant(SolarDayInput input, double seconds) {
    final micros = (seconds * 1000000).round().clamp(
      0,
      input.windowDuration.inMicroseconds,
    );
    return input.dayStartUtc.add(Duration(microseconds: micros));
  }

  /// Bisection on an already bracketed zero, with sub-millisecond resolution.
  static double _root(
    double Function(double) value,
    double left,
    double right,
  ) {
    var leftValue = value(left);
    if (leftValue == 0) return left;
    if (value(right) == 0) return right;
    while (right - left > _rootPrecisionSeconds) {
      final middle = (left + right) / 2;
      final middleValue = value(middle);
      if (middleValue == 0) return middle;
      if ((leftValue < 0) == (middleValue < 0)) {
        left = middle;
        leftValue = middleValue;
      } else {
        right = middle;
      }
    }
    return (left + right) / 2;
  }

  static _SolarPosition _position(SolarDayInput input, double seconds) {
    final epochDays =
        input.dayStartUtc.microsecondsSinceEpoch / Duration.microsecondsPerDay +
        seconds / _secondsPerDay;
    return _positionAt(epochDays, input.longitude);
  }

  static _SolarPosition _positionAt(double epochDays, double longitude) {
    final julianDay = epochDays + 2440587.5;
    final t = (julianDay - 2451545.0) / 36525;
    final meanLongitude = (280.46646 + t * (36000.76983 + t * 0.0003032)) % 360;
    final meanAnomaly = _radians(357.52911 + t * (35999.05029 - 0.0001537 * t));
    final eccentricity = 0.016708634 - t * (0.000042037 + 0.0000001267 * t);
    final center =
        math.sin(meanAnomaly) * (1.914602 - t * (0.004817 + 0.000014 * t)) +
        math.sin(2 * meanAnomaly) * (0.019993 - 0.000101 * t) +
        math.sin(3 * meanAnomaly) * 0.000289;
    final omega = _radians(125.04 - 1934.136 * t);
    final apparentLongitude = _radians(
      meanLongitude + center - 0.00569 - 0.00478 * math.sin(omega),
    );
    final obliquitySeconds =
        21.448 - t * (46.8150 + t * (0.00059 - t * 0.001813));
    final obliquity = _radians(
      23 + (26 + obliquitySeconds / 60) / 60 + 0.00256 * math.cos(omega),
    );
    final declination = math.asin(
      math.sin(obliquity) * math.sin(apparentLongitude),
    );
    final y = math.pow(math.tan(obliquity / 2), 2).toDouble();
    final longitudeRadians = _radians(meanLongitude);
    final equationOfTime =
        4 *
        _degrees(
          y * math.sin(2 * longitudeRadians) -
              2 * eccentricity * math.sin(meanAnomaly) +
              4 *
                  eccentricity *
                  y *
                  math.sin(meanAnomaly) *
                  math.cos(2 * longitudeRadians) -
              0.5 * y * y * math.sin(4 * longitudeRadians) -
              1.25 * eccentricity * eccentricity * math.sin(2 * meanAnomaly),
        );
    return _SolarPosition(
      declination,
      epochDays * 360 + longitude + equationOfTime / 4 - 180,
    );
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
  static double _degrees(double radians) => radians * 180 / math.pi;
}

class _SolarPosition {
  const _SolarPosition(this.declination, this.hourAngle);

  final double declination;
  final double hourAngle;
}
