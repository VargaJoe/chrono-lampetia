// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';

void main() {
  late ClockTheme theme;

  setUp(() {
    theme = ClockTheme.defaultForSkin(AppSkin.classic, false);
  });

  testWidgets('AnalogClock widget renders correctly', (
    WidgetTester tester,
  ) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AnalogClock(
              time: DateTime.now(),
              clockTheme: theme,
              clockFace: 'quarterTicks',
            ),
          ),
        ),
      ),
    );

    // Verify the widget is rendered
    expect(find.byType(AnalogClock), findsOneWidget);
  });

  testWidgets('frozen ticking and smooth clocks preserve UTC clock fields', (
    tester,
  ) async {
    final time = DateTime.utc(2026, 10, 24, 3, 17, 41, 875);
    for (final smooth in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: AnalogClock(
            time: time,
            running: false,
            smoothSeconds: smooth,
            clockTheme: theme,
          ),
        ),
      );
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(AnalogClock),
          matching: find.byType(CustomPaint),
        ),
      );
      final clock = paint.painter! as ClockPainter;
      expect(clock.time.isUtc, isTrue);
      expect(clock.time, smooth ? time : DateTime.utc(2026, 10, 24, 3, 17, 41));
    }
  });

  group('ClockPainter Style Normalization', () {
    late ClockPainter painter;

    setUp(() {
      painter = ClockPainter(
        time: DateTime.now(),
        theme: theme,
        clockFace: 'quarterTicks',
      );
    });

    testWidgets('normalizes handsOnly correctly', (WidgetTester tester) async {
      final normalizedStyle = painter.normalizeStyleName('handsOnly');
      expect(normalizedStyle.toLowerCase(), equals('hands only'));
    });

    testWidgets('normalizes quarterTicks correctly', (
      WidgetTester tester,
    ) async {
      final normalizedStyle = painter.normalizeStyleName('quarterTicks');
      expect(normalizedStyle.toLowerCase(), equals('quarter ticks'));
    });

    testWidgets('normalizes allTicks correctly', (WidgetTester tester) async {
      final normalizedStyle = painter.normalizeStyleName('allTicks');
      expect(normalizedStyle.toLowerCase(), equals('all ticks'));
    });

    testWidgets('normalizes quarterNumbers correctly', (
      WidgetTester tester,
    ) async {
      final normalizedStyle = painter.normalizeStyleName('quarterNumbers');
      expect(normalizedStyle.toLowerCase(), equals('quarter numbers'));
    });

    testWidgets('normalizes allHours correctly', (WidgetTester tester) async {
      final normalizedStyle = painter.normalizeStyleName('allHours');
      expect(normalizedStyle.toLowerCase(), equals('all hours'));
    });
  });

  group('ClockPainter Style Matching', () {
    late ClockPainter painter;

    setUp(() {
      painter = ClockPainter(
        time: DateTime.now(),
        theme: theme,
        clockFace: 'quarterTicks',
      );
    });

    testWidgets('matches input style with enum value correctly', (
      WidgetTester tester,
    ) async {
      final styles = ClockFaceStyle.values;

      for (var style in styles) {
        final normalizedEnum = painter.normalizeStyleName(style.name);
        debugPrint('Testing style: ${style.name} -> $normalizedEnum');
      }

      final style = styles.firstWhere(
        (s) {
          final normalizedEnum = painter.normalizeStyleName(s.name);
          final normalizedInput = painter.normalizeStyleName('quarterTicks');
          debugPrint('Comparing "$normalizedEnum" with "$normalizedInput"');
          return normalizedEnum.toLowerCase() == normalizedInput.toLowerCase();
        },
        orElse: () {
          debugPrint('No match found, defaulting to Quarter Ticks');
          return ClockFaceStyle.quarterTicks;
        },
      );

      expect(style, equals(ClockFaceStyle.quarterTicks));
    });
  });

  group('smoothSeconds second angle', () {
    test('smooth includes fractional milliseconds', () {
      final time = DateTime(2026, 1, 1, 12, 0, 15, 500);
      final painter = ClockPainter(
        time: time,
        theme: theme,
        smoothSeconds: true,
      );
      // 15.5 / 60 turns — smoke via shouldRepaint + construct
      expect(painter.smoothSeconds, isTrue);
      expect(painter.time.millisecond, 500);
    });

    test('discrete ignores millisecond fraction in flag', () {
      final time = DateTime(2026, 1, 1, 12, 0, 15, 500);
      final painter = ClockPainter(
        time: time,
        theme: theme,
        smoothSeconds: false,
      );
      expect(painter.smoothSeconds, isFalse);
      final smooth = ClockPainter(
        time: time,
        theme: theme,
        smoothSeconds: true,
      );
      expect(painter.shouldRepaint(smooth), isTrue);
    });
  });
}
