// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math';

import 'package:flutter/foundation.dart';

/// Computes apparent solar time from an instant, longitude, and EoT.
///
/// Apparent solar time here is Local Solar Time (LST) per the common
/// PVEducation / NOAA-style approximation:
///   TC = 4 * (longitude - LSTM) + EoT
///   LST = LT + TC
/// where LSTM = 15° × timezone-offset-in-hours (fractional hours allowed).
///
/// Latitude is not used by this formula (kept for API stability / future
/// altitude or sunrise hooks). Do not invent a latitude term for AST.
class SolarTimeCalculator {
  /// Calculates apparent solar time for [longitude] at the instant [date].
  ///
  /// The returned UTC [DateTime] is a zone-neutral clock representation: its
  /// fields contain the solar date and time, rather than an instant to convert
  /// with `toLocal()`. Read or format its fields directly. UTC and local inputs
  /// for the same instant therefore produce identical solar clock values.
  ///
  /// Adding a correction to a local [DateTime] can cross a daylight-saving
  /// transition and change its civil offset. Calculate from UTC instead, where
  /// the longitude and EoT corrections cannot pick up a DST jump.
  ///
  /// [latitude] is currently unused (EoT + longitude correction only).
  DateTime calculateSolarTime({
    required double latitude,
    required double longitude,
    required DateTime date,
  }) {
    // latitude intentionally unused — apparent solar time needs lon + EoT only.
    final correction = correctionFor(
      longitude: longitude,
      timeZoneOffset: Duration.zero,
      date: date,
    );
    return date.toUtc().add(correction);
  }

  /// Difference between the solar clock and the input civil clock.
  ///
  /// [solarTime] uses the clock representation returned by [calculateSolarTime].
  /// Compare calendar fields, not instants: the solar value's UTC marker only
  /// prevents timezone conversion, while [localTime] may have a civil offset.
  Duration calculateOffset({
    required DateTime solarTime,
    required DateTime localTime,
  }) {
    final solarClock = _clockFieldsAsUtc(solarTime);
    final civilClock = _clockFieldsAsUtc(localTime);
    return solarClock.difference(civilClock);
  }

  DateTime _clockFieldsAsUtc(DateTime date) => DateTime.utc(
    date.year,
    date.month,
    date.day,
    date.hour,
    date.minute,
    date.second,
    date.millisecond,
    date.microsecond,
  );

  /// Local Standard Time Meridian in degrees for a civil timezone offset.
  ///
  /// Uses fractional hours (`inMinutes / 60`) so zones like India (+5:30)
  /// map to LSTM 82.5°, not 75°.
  @visibleForTesting
  double lstmDegrees(Duration timeZoneOffset) {
    final tzHours = timeZoneOffset.inMinutes / 60.0;
    return tzHours * 15.0;
  }

  /// Full time-correction Duration (longitude + EoT), rounded to whole seconds.
  @visibleForTesting
  Duration correctionFor({
    required double longitude,
    required Duration timeZoneOffset,
    required DateTime date,
  }) {
    final minutes = timeCorrectionMinutes(
      longitude: longitude,
      timeZoneOffset: timeZoneOffset,
      date: date,
    );
    // Preserve sub-minute correction; round to nearest second (not whole minute).
    final seconds = (minutes * 60.0).round();
    return Duration(seconds: seconds);
  }

  /// Time correction in fractional minutes: `4*(lon - LSTM) + EoT`.
  @visibleForTesting
  double timeCorrectionMinutes({
    required double longitude,
    required Duration timeZoneOffset,
    required DateTime date,
  }) {
    final dayOfYear = _dayOfYear(date.toUtc());
    final b = _calculateB(dayOfYear);
    final eotMinutes = _calculateEquationOfTime(b);
    final lstm = lstmDegrees(timeZoneOffset);
    final longitudeCorrectionMinutes = 4.0 * (longitude - lstm);
    return longitudeCorrectionMinutes + eotMinutes;
  }

  /// Day of year (1 = Jan 1).
  int _dayOfYear(DateTime date) {
    return date.difference(DateTime.utc(date.year, 1, 1)).inDays + 1;
  }

  /// B angle (radians) for the PVEducation EoT approximation.
  ///
  /// Source formula uses day-of-year only: `B = 360/365 * (d - 81)` (degrees).
  /// Time-of-day is not part of that source formula, so it is not a parameter.
  double _calculateB(int dayOfYear) {
    final bDegrees = (360.0 / 365.0) * (dayOfYear - 81);
    return bDegrees * pi / 180.0;
  }

  /// Equation of Time in minutes (PVEducation simplified formula).
  double _calculateEquationOfTime(double bRadians) {
    return 9.87 * sin(2 * bRadians) -
        7.53 * cos(bRadians) -
        1.5 * sin(bRadians);
  }
}
