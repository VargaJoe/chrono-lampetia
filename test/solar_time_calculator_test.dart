// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/solar_time_calculator.dart';

void main() {
  late SolarTimeCalculator calc;

  setUp(() {
    calc = SolarTimeCalculator();
  });

  DateTime solar(DateTime date, {double longitude = 19.04}) =>
      calc.calculateSolarTime(latitude: 47.5, longitude: longitude, date: date);

  group('LSTM / timezone fractional hours', () {
    test('India +5:30 yields LSTM 82.5, not 75', () {
      expect(calc.lstmDegrees(const Duration(hours: 5, minutes: 30)), 82.5);
      expect(calc.lstmDegrees(const Duration(hours: 5)), 75.0);
    });

    test('half-hour and 45-minute zones stay fractional', () {
      expect(calc.lstmDegrees(const Duration(hours: 5, minutes: 45)), 86.25);
      expect(calc.lstmDegrees(const Duration(minutes: -210)), -52.5);
    });
  });

  group('solar clock representation', () {
    test(
      'native UTC and local inputs for one instant have identical fields',
      () {
        final local = DateTime(2026, 3, 29, 3, 15);
        final fromLocal = solar(local);
        final fromUtc = solar(local.toUtc());

        expect(fromLocal.isUtc, isTrue);
        expect(fromLocal, fromUtc);
        expect(
          calc.calculateOffset(solarTime: fromLocal, localTime: local),
          calc.correctionFor(
            longitude: 19.04,
            timeZoneOffset: local.timeZoneOffset,
            date: local,
          ),
        );
      },
    );

    test('Budapest summer solar clock has the expected civil offset', () {
      final local = _CivilDateTime.budapest(DateTime.utc(2026, 6, 21, 10));
      final result = solar(local);

      expect(result, DateTime.utc(2026, 6, 21, 11, 14, 43));
      expect(
        calc.calculateOffset(solarTime: result, localTime: local),
        const Duration(minutes: -45, seconds: -17),
      );
    });

    test('preserves input milliseconds and microseconds', () {
      final instant = DateTime.utc(2026, 6, 21, 12, 0, 0, 123, 456);

      expect(solar(instant), DateTime.utc(2026, 6, 21, 13, 14, 43, 123, 456));
    });

    test('offset compares clock fields regardless of UTC or local storage', () {
      for (final solarClock in [
        DateTime.utc(2026, 6, 21, 11, 30, 45, 123, 456),
        DateTime(2026, 6, 21, 11, 30, 45, 123, 456),
      ]) {
        for (final civilClock in [
          DateTime.utc(2026, 6, 21, 12, 30, 45, 123, 456),
          DateTime(2026, 6, 21, 12, 30, 45, 123, 456),
        ]) {
          expect(
            calc.calculateOffset(solarTime: solarClock, localTime: civilClock),
            const Duration(hours: -1),
          );
        }
      }
    });

    test('latitude does not affect apparent solar time', () {
      final instant = DateTime.utc(2026, 6, 21, 12);
      final north = calc.calculateSolarTime(
        latitude: 90,
        longitude: 19.04,
        date: instant,
      );
      final south = calc.calculateSolarTime(
        latitude: -90,
        longitude: 19.04,
        date: instant,
      );

      expect(north, south);
    });
  });

  group('Budapest daylight-saving transitions', () {
    test('spring correction does not jump back through the missing hour', () {
      // 03:15 CEST; adding the old civil correction crossed into CET.
      final local = _CivilDateTime.budapest(DateTime.utc(2026, 3, 29, 1, 15));
      final result = solar(local);

      expect(local.hour, 3);
      expect(result, DateTime.utc(2026, 3, 29, 2, 25, 52));
      expect(
        calc.calculateOffset(solarTime: result, localTime: local),
        const Duration(minutes: -49, seconds: -8),
      );
      expect(result, solar(local.toUtc()));
    });

    test('spring transition advances solar time by elapsed time', () {
      final before = _CivilDateTime.budapest(
        DateTime.utc(2026, 3, 29, 0, 59, 30),
      );
      final after = before.add(const Duration(minutes: 1));

      expect(before.hour, 1);
      expect(after.hour, 3);
      expect(
        solar(after).difference(solar(before)),
        const Duration(minutes: 1),
      );
      expect(
        calc.calculateOffset(solarTime: solar(after), localTime: after) -
            calc.calculateOffset(solarTime: solar(before), localTime: before),
        const Duration(hours: -1),
      );
    });

    test('autumn repeated civil hour retains two distinct solar times', () {
      final first = _CivilDateTime.budapest(DateTime.utc(2026, 10, 25, 0, 15));
      final second = first.add(const Duration(hours: 1));
      final firstSolar = solar(first);
      final secondSolar = solar(second);

      expect(first.hour, 2);
      expect(second.hour, 2);
      expect(firstSolar, DateTime.utc(2026, 10, 25, 1, 47, 24));
      expect(secondSolar, DateTime.utc(2026, 10, 25, 2, 47, 24));
      expect(
        calc.calculateOffset(solarTime: firstSolar, localTime: first),
        const Duration(minutes: -27, seconds: -36),
      );
      expect(
        calc.calculateOffset(solarTime: secondSolar, localTime: second),
        const Duration(minutes: 32, seconds: 24),
      );
      expect(secondSolar, solar(second.toUtc()));
    });

    test('autumn transition advances solar time by elapsed time', () {
      final before = _CivilDateTime.budapest(
        DateTime.utc(2026, 10, 25, 0, 59, 30),
      );
      final after = before.add(const Duration(minutes: 1));

      expect(before.hour, 2);
      expect(after.hour, 2);
      expect(
        solar(after).difference(solar(before)),
        const Duration(minutes: 1),
      );
    });
  });

  group('date and year boundaries', () {
    test('east longitude can move solar date into the next year', () {
      final instant = DateTime.utc(2026, 12, 31, 23, 45);
      final result = solar(instant, longitude: 30);

      expect(result, DateTime.utc(2027, 1, 1, 1, 41, 45));
      expect(
        calc.calculateOffset(solarTime: result, localTime: instant),
        const Duration(hours: 1, minutes: 56, seconds: 45),
      );
    });

    test('west longitude can move solar date into the previous year', () {
      final instant = DateTime.utc(2027, 1, 1, 0, 15);
      final result = solar(instant, longitude: -130);

      expect(result, DateTime.utc(2026, 12, 31, 15, 31, 18));
      expect(
        calc.calculateOffset(solarTime: result, localTime: instant),
        const Duration(hours: -8, minutes: -43, seconds: -42),
      );
    });

    test('EoT retains UTC day when the civil date is in the next year', () {
      final instant = DateTime.utc(2026, 12, 31, 23, 45);
      final local = _CivilDateTime.fixed(instant, const Duration(hours: 2));

      expect(local.year, 2027);
      expect(solar(local, longitude: 30), DateTime.utc(2027, 1, 1, 1, 41, 45));
      expect(solar(local, longitude: 30), solar(instant, longitude: 30));
      expect(
        calc.calculateOffset(
          solarTime: solar(local, longitude: 30),
          localTime: local,
        ),
        const Duration(minutes: -3, seconds: -15),
      );
    });
  });

  group('fractional civil zones', () {
    for (final sample in [
      (
        label: 'India +05:30',
        offset: const Duration(hours: 5, minutes: 30),
        instant: DateTime.utc(2026, 6, 21, 6, 30),
        longitude: 77.209,
        expected: DateTime.utc(2026, 6, 21, 11, 37, 23),
        correction: const Duration(minutes: -22, seconds: -37),
      ),
      (
        label: 'Nepal +05:45',
        offset: const Duration(hours: 5, minutes: 45),
        instant: DateTime.utc(2026, 6, 21, 6, 15),
        longitude: 85.324,
        expected: DateTime.utc(2026, 6, 21, 11, 54, 51),
        correction: const Duration(minutes: -5, seconds: -9),
      ),
      (
        label: 'western half-hour zone -03:30',
        offset: const Duration(hours: -3, minutes: -30),
        instant: DateTime.utc(2026, 6, 21, 15, 30),
        longitude: -52.71,
        expected: DateTime.utc(2026, 6, 21, 11, 57, 43),
        correction: const Duration(minutes: -2, seconds: -17),
      ),
    ]) {
      test(sample.label, () {
        final local = _CivilDateTime.fixed(sample.instant, sample.offset);
        final result = solar(local, longitude: sample.longitude);

        expect(local.hour, 12);
        expect(result, sample.expected);
        expect(result, solar(sample.instant, longitude: sample.longitude));
        expect(
          calc.calculateOffset(solarTime: result, localTime: local),
          sample.correction,
        );
        expect(
          calc.correctionFor(
            longitude: sample.longitude,
            timeZoneOffset: sample.offset,
            date: local,
          ),
          sample.correction,
        );
      });
    }
  });

  group('longitude correction', () {
    test('longitude west of western LSTM yields negative correction', () {
      final correction = calc.correctionFor(
        longitude: -130,
        timeZoneOffset: const Duration(hours: -8),
        date: DateTime.utc(2024, 3, 20, 12),
      );

      expect(correction.isNegative, isTrue);
      expect(calc.lstmDegrees(const Duration(hours: -8)), -120);
    });

    test('longitude east of western LSTM has positive longitude term', () {
      const longitude = -74.0;
      const zone = Duration(hours: -5);
      final instant = DateTime.utc(2026, 1, 1);
      final local = _CivilDateTime.fixed(instant, zone);

      expect(4 * (longitude - calc.lstmDegrees(zone)), 4);
      expect(
        solar(local, longitude: longitude),
        DateTime.utc(2025, 12, 31, 19, 0, 18),
      );
      expect(
        calc.calculateOffset(
          solarTime: solar(local, longitude: longitude),
          localTime: local,
        ),
        const Duration(seconds: 18),
      );
    });

    test('correction preserves seconds rather than rounding whole minutes', () {
      final date = DateTime.utc(2024, 1, 1);
      final minutes = calc.timeCorrectionMinutes(
        longitude: 1,
        timeZoneOffset: Duration.zero,
        date: date,
      );
      final correction = calc.correctionFor(
        longitude: 1,
        timeZoneOffset: Duration.zero,
        date: date,
      );

      expect(correction.inSeconds, (minutes * 60).round());
      expect(correction.inSeconds % 60, isNot(0));
    });
  });
}

/// Civil views of real UTC instants, independent of the test machine's timezone.
///
/// `add` follows instant arithmetic and resolves the offset again, just like a
/// native local DateTime across DST. Only the DateTime surface used here is
/// implemented; unexpected operations fail instead of returning mock defaults.
class _CivilDateTime implements DateTime {
  _CivilDateTime(this._instant, this._offsetAt);

  _CivilDateTime.fixed(DateTime instant, Duration offset)
    : this(instant, (_) => offset);

  _CivilDateTime.budapest(DateTime instant) : this(instant, _budapestOffset);

  final DateTime _instant;
  final Duration Function(DateTime) _offsetAt;

  static Duration _budapestOffset(DateTime instant) =>
      !instant.isBefore(DateTime.utc(2026, 3, 29, 1)) &&
              instant.isBefore(DateTime.utc(2026, 10, 25, 1))
          ? const Duration(hours: 2)
          : const Duration(hours: 1);

  DateTime get _civil => _instant.add(timeZoneOffset);

  @override
  Duration get timeZoneOffset => _offsetAt(_instant);

  @override
  bool get isUtc => false;

  @override
  DateTime toUtc() => _instant;

  @override
  DateTime add(Duration duration) =>
      _CivilDateTime(_instant.add(duration), _offsetAt);

  @override
  int get year => _civil.year;

  @override
  int get month => _civil.month;

  @override
  int get day => _civil.day;

  @override
  int get hour => _civil.hour;

  @override
  int get minute => _civil.minute;

  @override
  int get second => _civil.second;

  @override
  int get millisecond => _civil.millisecond;

  @override
  int get microsecond => _civil.microsecond;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
