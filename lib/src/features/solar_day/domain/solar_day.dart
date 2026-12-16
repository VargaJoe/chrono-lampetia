// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

/// A device civil day, expressed as real UTC instants, at one location.
///
/// The caller supplies both device-midnight bounds so daylight-saving changes
/// are preserved. Longitude is east-positive; latitude is north-positive.
class SolarDayInput {
  SolarDayInput({
    required this.latitude,
    required this.longitude,
    required this.dayStartUtc,
    required this.dayEndUtc,
  }) {
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      throw ArgumentError.value(latitude, 'latitude', 'Must be within -90..90');
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      throw ArgumentError.value(
        longitude,
        'longitude',
        'Must be within -180..180',
      );
    }
    if (!dayStartUtc.isUtc || !dayEndUtc.isUtc) {
      throw ArgumentError('Civil-day bounds must be UTC instants');
    }
    final length = dayEndUtc.difference(dayStartUtc);
    if (length < const Duration(hours: 23) ||
        length > const Duration(hours: 25)) {
      throw ArgumentError('A civil-day window must be between 23 and 25 hours');
    }
  }

  final double latitude;
  final double longitude;
  final DateTime dayStartUtc;
  final DateTime dayEndUtc;

  Duration get windowDuration => dayEndUtc.difference(dayStartUtc);

  @override
  bool operator ==(Object other) =>
      other is SolarDayInput &&
      latitude == other.latitude &&
      longitude == other.longitude &&
      dayStartUtc == other.dayStartUtc &&
      dayEndUtc == other.dayEndUtc;

  @override
  int get hashCode => Object.hash(latitude, longitude, dayStartUtc, dayEndUtc);
}

enum SolarDayCondition {
  /// One sunrise, meridian transit, and sunset, in that order, in the window.
  normal,

  /// The Sun remains above the rise/set threshold throughout the window.
  polarDay,

  /// The Sun remains below the rise/set threshold throughout the window.
  polarNight,

  /// The civil window clips, reorders, or repeats the location's solar events.
  partial,
}

/// A daylight segment clipped to the supplied civil-day bounds.
class SolarDaylightInterval {
  const SolarDaylightInterval({required this.startUtc, required this.endUtc});

  final DateTime startUtc;
  final DateTime endUtc;

  Duration get duration => endUtc.difference(startUtc);
}

/// Offline, level-horizon estimates. Event times are actual UTC instants.
///
/// The event lists are chronological and contain only events in [input]'s
/// half-open window [dayStartUtc, dayEndUtc). An unusual civil-day/location
/// combination can contain no transit, or two events of the same kind.
class SolarDayResult {
  SolarDayResult({
    required this.input,
    required List<DateTime> sunrisesUtc,
    required List<DateTime> solarNoonsUtc,
    required List<DateTime> sunsetsUtc,
    required List<SolarDaylightInterval> daylightIntervals,
    required this.condition,
  }) : sunrisesUtc = List.unmodifiable(sunrisesUtc),
       solarNoonsUtc = List.unmodifiable(solarNoonsUtc),
       sunsetsUtc = List.unmodifiable(sunsetsUtc),
       daylightIntervals = List.unmodifiable(daylightIntervals);

  final SolarDayInput input;
  final List<DateTime> sunrisesUtc;
  final List<DateTime> solarNoonsUtc;
  final List<DateTime> sunsetsUtc;
  final List<SolarDaylightInterval> daylightIntervals;
  final SolarDayCondition condition;

  DateTime? get sunriseUtc => sunrisesUtc.firstOrNull;
  DateTime? get solarNoonUtc => solarNoonsUtc.firstOrNull;
  DateTime? get sunsetUtc => sunsetsUtc.firstOrNull;

  Duration get daylightDuration => daylightIntervals.fold(
    Duration.zero,
    (total, interval) => total + interval.duration,
  );
}
