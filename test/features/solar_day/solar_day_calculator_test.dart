// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/features/solar_day/application/solar_day_calculator.dart';
import 'package:solar_time/src/features/solar_day/domain/solar_day.dart';

void main() {
  const calculator = SolarDayCalculator();

  group('independent US Naval Observatory reference days', () {
    // Retrieved 2026-10-25 from the USNO Complete Sun and Moon Data API:
    // https://aa.usno.navy.mil/data/api#rstt
    // https://aa.usno.navy.mil/api/rstt/oneday?date=DATE&coords=LAT,LON&tz=TZ&dst=false
    // The expected values below are the API's minute-rounded Rise, Upper
    // Transit, and Set, converted to UTC using its explicitly requested offset.
    // They were not produced by this calculator. Two minutes allow minute
    // rounding and differences between the NOAA and USNO solar models.
    const references = <_ReferenceDay>[
      _ReferenceDay(
        'Budapest equinox',
        47.4979,
        19.0402,
        '2024-03-19T23:00Z',
        '2024-03-20T23:00Z',
        '2024-03-20T04:46Z',
        '2024-03-20T10:51Z',
        '2024-03-20T16:57Z',
        '2024-03-20',
        1,
      ),
      _ReferenceDay(
        'New York northern solstice and UTC midnight',
        40.7128,
        -74.0060,
        '2024-06-21T04:00Z',
        '2024-06-22T04:00Z',
        '2024-06-21T09:25Z',
        '2024-06-21T16:58Z',
        '2024-06-22T00:31Z',
        '2024-06-21',
        -4,
      ),
      _ReferenceDay(
        'Sydney southern solstice',
        -33.8688,
        151.2093,
        '2024-12-20T13:00Z',
        '2024-12-21T13:00Z',
        '2024-12-20T18:41Z',
        '2024-12-21T01:53Z',
        '2024-12-21T09:06Z',
        '2024-12-21',
        11,
      ),
      _ReferenceDay(
        'Cape Town southern winter',
        -33.9249,
        18.4241,
        '2024-06-20T22:00Z',
        '2024-06-21T22:00Z',
        '2024-06-21T05:51Z',
        '2024-06-21T10:48Z',
        '2024-06-21T15:45Z',
        '2024-06-21',
        2,
      ),
      _ReferenceDay(
        'Santiago southern and western hemispheres',
        -33.4489,
        -70.6693,
        '2024-12-21T03:00Z',
        '2024-12-22T03:00Z',
        '2024-12-21T09:30Z',
        '2024-12-21T16:41Z',
        '2024-12-21T23:52Z',
        '2024-12-21',
        -3,
      ),
      _ReferenceDay(
        'Budapest 23-hour spring civil day',
        47.4979,
        19.0402,
        '2026-03-28T23:00Z',
        '2026-03-29T22:00Z',
        '2026-03-29T04:29Z',
        '2026-03-29T10:49Z',
        '2026-03-29T17:09Z',
        '2026-03-29',
        2,
      ),
      _ReferenceDay(
        'Budapest 25-hour autumn civil day',
        47.4979,
        19.0402,
        '2026-10-24T22:00Z',
        '2026-10-25T23:00Z',
        '2026-10-25T05:17Z',
        '2026-10-25T10:28Z',
        '2026-10-25T15:38Z',
        '2026-10-25',
        1,
      ),
      _ReferenceDay(
        'Auckland UTC year rollover',
        -36.8485,
        174.7633,
        '2024-12-31T11:00Z',
        '2025-01-01T11:00Z',
        '2024-12-31T17:05Z',
        '2025-01-01T00:24Z',
        '2025-01-01T07:43Z',
        '2025-01-01',
        13,
      ),
    ];

    for (final reference in references) {
      test(reference.label, () {
        final result = calculator.calculate(reference.input);

        _expectNear(result.sunriseUtc, reference.rise, reference.source);
        _expectNear(result.solarNoonUtc, reference.noon, reference.source);
        _expectNear(result.sunsetUtc, reference.set, reference.source);
        expect(result.condition, SolarDayCondition.normal);
        expect(result.daylightIntervals, hasLength(1));
        expect(
          (result.daylightDuration -
                  DateTime.parse(
                    reference.set,
                  ).difference(DateTime.parse(reference.rise)))
              .inSeconds
              .abs(),
          lessThan(180),
        );
        _expectConsistent(result);
      });
    }
  });

  group('polar and grazing events', () {
    for (final northern in [true, false]) {
      for (final summer in [true, false]) {
        test(
          '${northern ? 'north' : 'south'} polar ${summer ? 'day' : 'night'}',
          () {
            // Tromso's northern classifications independently agree with USNO:
            // date=2024-06-21 / 2024-12-21, coords=69.6492,18.9553.
            final month = northern == summer ? 6 : 12;
            final input = SolarDayInput(
              latitude: northern ? 69.6492 : -69.6492,
              longitude: 18.9553,
              dayStartUtc: DateTime.utc(2024, month, 21),
              dayEndUtc: DateTime.utc(2024, month, 22),
            );
            final result = calculator.calculate(input);

            expect(result.sunriseUtc, isNull);
            expect(result.sunsetUtc, isNull);
            expect(result.solarNoonUtc, isNotNull);
            expect(
              result.condition,
              summer
                  ? SolarDayCondition.polarDay
                  : SolarDayCondition.polarNight,
            );
            expect(
              result.daylightDuration,
              summer ? input.windowDuration : Duration.zero,
            );
            _expectConsistent(result);
          },
        );
      }
    }

    test('finds a grazing winter day shorter than the scan interval', () {
      final result = calculator.calculate(
        SolarDayInput(
          latitude: 67.394,
          longitude: 19.0402,
          dayStartUtc: DateTime.utc(2024, 12, 21),
          dayEndUtc: DateTime.utc(2024, 12, 22),
        ),
      );

      expect(result.sunrisesUtc, hasLength(1));
      expect(result.sunsetsUtc, hasLength(1));
      expect(result.daylightDuration, greaterThan(Duration.zero));
      expect(result.daylightDuration, lessThan(const Duration(minutes: 5)));
      _expectConsistent(result);
    });

    test('exact geographic poles remain finite', () {
      for (final latitude in [-90.0, 90.0]) {
        final result = calculator.calculate(
          SolarDayInput(
            latitude: latitude,
            longitude: -180,
            dayStartUtc: DateTime.utc(2024, 6, 21),
            dayEndUtc: DateTime.utc(2024, 6, 22),
          ),
        );
        expect(result.sunrisesUtc, isEmpty);
        expect(result.sunsetsUtc, isEmpty);
        expect(result.daylightDuration.inHours, latitude > 0 ? 24 : 0);
        _expectConsistent(result);
      }
    });
  });

  group('civil-window clipping and repeated events', () {
    test(
      'a remote 23-hour day may contain sunset before sunrise and no noon',
      () {
        final result = calculator.calculate(
          SolarDayInput(
            latitude: 0,
            longitude: 180,
            dayStartUtc: DateTime.utc(2025, 1, 1, 0, 30),
            dayEndUtc: DateTime.utc(2025, 1, 1, 23, 30),
          ),
        );

        expect(result.solarNoonUtc, isNull);
        expect(result.sunsetUtc!.isBefore(result.sunriseUtc!), isTrue);
        expect(result.condition, SolarDayCondition.partial);
        expect(result.daylightIntervals, hasLength(2));
        expect(
          result.daylightIntervals.first.startUtc,
          result.input.dayStartUtc,
        );
        expect(result.daylightIntervals.last.endUtc, result.input.dayEndUtc);
        _expectConsistent(result);
      },
    );

    test('25 hours preserve both sunrises across a year boundary', () {
      final result = calculator.calculate(
        SolarDayInput(
          latitude: 0,
          longitude: 180,
          dayStartUtc: DateTime.utc(2024, 12, 31, 17, 30),
          dayEndUtc: DateTime.utc(2025, 1, 1, 18, 30),
        ),
      );

      expect(result.sunrisesUtc, hasLength(2));
      expect(result.sunriseUtc, result.sunrisesUtc.first);
      expect(result.daylightIntervals, hasLength(2));
      expect(result.condition, SolarDayCondition.partial);
      _expectConsistent(result);
    });

    test('25 hours can contain two meridian transits', () {
      final result = calculator.calculate(
        SolarDayInput(
          latitude: 0,
          longitude: 180,
          dayStartUtc: DateTime.utc(2024, 12, 31, 23, 30),
          dayEndUtc: DateTime.utc(2025, 1, 2, 0, 30),
        ),
      );

      expect(result.solarNoonsUtc, hasLength(2));
      expect(result.condition, SolarDayCondition.partial);
      _expectConsistent(result);
    });

    test('east and west date-line representations describe one location', () {
      SolarDayResult atLongitude(double longitude) => calculator.calculate(
        SolarDayInput(
          latitude: 12,
          longitude: longitude,
          dayStartUtc: DateTime.utc(2025, 1, 1),
          dayEndUtc: DateTime.utc(2025, 1, 2),
        ),
      );
      final east = atLongitude(180);
      final west = atLongitude(-180);
      for (final pair in [
        (east.sunriseUtc!, west.sunriseUtc!),
        (east.solarNoonUtc!, west.solarNoonUtc!),
        (east.sunsetUtc!, west.sunsetUtc!),
      ]) {
        expect(pair.$1.difference(pair.$2).inMilliseconds.abs(), lessThan(10));
      }
      _expectConsistent(east);
      _expectConsistent(west);
    });
  });

  group('input and immutable result contract', () {
    SolarDayInput input({
      double latitude = 47.5,
      double longitude = 19.04,
      DateTime? start,
      DateTime? end,
    }) => SolarDayInput(
      latitude: latitude,
      longitude: longitude,
      dayStartUtc: start ?? DateTime.utc(2025, 1, 1),
      dayEndUtc: end ?? DateTime.utc(2025, 1, 2),
    );

    test('rejects invalid and nonfinite coordinates', () {
      for (final latitude in [-90.1, 90.1, double.nan, double.infinity]) {
        expect(() => input(latitude: latitude), throwsArgumentError);
      }
      for (final longitude in [-180.1, 180.1, double.nan, -double.infinity]) {
        expect(() => input(longitude: longitude), throwsArgumentError);
      }
    });

    test('rejects local, reversed, empty, or non-civil-day windows', () {
      expect(() => input(start: DateTime(2025, 1, 1)), throwsArgumentError);
      expect(() => input(end: DateTime(2025, 1, 2)), throwsArgumentError);
      for (final end in [
        DateTime.utc(2024, 12, 31),
        DateTime.utc(2025, 1, 1),
        DateTime.utc(2025, 1, 1, 22, 59),
        DateTime.utc(2025, 1, 2, 1, 1),
      ]) {
        expect(() => input(end: end), throwsArgumentError);
      }
    });

    test('supports fractional daylight-saving changes', () {
      for (final hours in [23.0, 23.5, 24.0, 24.5, 25.0]) {
        final start = DateTime.utc(2025, 1, 1);
        final result = calculator.calculate(
          input(
            start: start,
            end: start.add(Duration(minutes: (hours * 60).round())),
          ),
        );
        _expectConsistent(result);
      }
    });

    test(
      'value equality supports a cache and output lists are unmodifiable',
      () {
        expect(input(), input());
        expect(input().hashCode, input().hashCode);
        expect(input(), isNot(input(longitude: 20)));
        final result = calculator.calculate(input());
        expect(() => result.sunrisesUtc.clear(), throwsUnsupportedError);
        expect(() => result.solarNoonsUtc.clear(), throwsUnsupportedError);
        expect(() => result.sunsetsUtc.clear(), throwsUnsupportedError);
        expect(() => result.daylightIntervals.clear(), throwsUnsupportedError);
      },
    );
  });
}

void _expectNear(DateTime? actual, String expected, String source) {
  expect(actual, isNotNull, reason: source);
  expect(
    actual!.difference(DateTime.parse(expected)).inSeconds.abs(),
    lessThanOrEqualTo(120),
    reason: '$source expected $expected, got $actual',
  );
}

void _expectConsistent(SolarDayResult result) {
  final input = result.input;
  for (final event in [
    ...result.sunrisesUtc,
    ...result.solarNoonsUtc,
    ...result.sunsetsUtc,
  ]) {
    expect(event.isUtc, isTrue);
    expect(event.isBefore(input.dayStartUtc), isFalse);
    expect(event.isBefore(input.dayEndUtc), isTrue);
  }
  var total = Duration.zero;
  DateTime? previousEnd;
  for (final interval in result.daylightIntervals) {
    expect(interval.startUtc.isUtc && interval.endUtc.isUtc, isTrue);
    expect(interval.startUtc.isBefore(input.dayStartUtc), isFalse);
    expect(interval.endUtc.isAfter(input.dayEndUtc), isFalse);
    expect(interval.endUtc.isAfter(interval.startUtc), isTrue);
    if (previousEnd != null) {
      expect(interval.startUtc.isBefore(previousEnd), isFalse);
    }
    total += interval.duration;
    previousEnd = interval.endUtc;
  }
  expect(result.daylightDuration, total);
  expect(total, greaterThanOrEqualTo(Duration.zero));
  expect(total, lessThanOrEqualTo(input.windowDuration));
}

class _ReferenceDay {
  const _ReferenceDay(
    this.label,
    this.latitude,
    this.longitude,
    this.start,
    this.end,
    this.rise,
    this.noon,
    this.set,
    this.civilDate,
    this.utcOffset,
  );

  final String label;
  final double latitude;
  final double longitude;
  final String start;
  final String end;
  final String rise;
  final String noon;
  final String set;
  final String civilDate;
  final int utcOffset;

  SolarDayInput get input => SolarDayInput(
    latitude: latitude,
    longitude: longitude,
    dayStartUtc: DateTime.parse(start),
    dayEndUtc: DateTime.parse(end),
  );

  String get source =>
      'https://aa.usno.navy.mil/api/rstt/oneday?date=$civilDate'
      '&coords=$latitude,$longitude&tz=$utcOffset&dst=false';
}
