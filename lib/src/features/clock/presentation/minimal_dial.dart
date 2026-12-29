// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

part of 'analog_clock.dart';

/// For days longer than 18 hours, gradually wrap the ends of the guide
/// toward midnight so a change into polar day never moves the sun abruptly.
@visibleForTesting
double solarArcSweep(double limit) {
  final wrap = ((limit - pi * .75) / (pi * .25)).clamp(0, 1);
  return pi * .5 * (1 + wrap);
}

extension _MinimalDial on ClockPainter {
  // A 304-unit common dial keeps the hand, index and rim proportions identical
  // on the home screen and in the smaller launcher bitmaps.
  void _paintMinimal(Canvas canvas, Offset center, double radius) {
    final style = _resolveStyle();
    final sun = minimalStyle == 'sunArc';
    final disc = minimalStyle == 'disc';
    final framed = style.showsFrame;
    final dark = theme.analogHourHand.computeLuminance() > .5;
    final inverted =
        disc &&
        framed &&
        showMarkings &&
        drawFaceBackground &&
        theme.analogClockFace.a > 0;
    final disk = dark ? const Color(0xff252729) : const Color(0xff181a1b);
    final ink =
        inverted
            ? (dark ? const Color(0xffe1e2db) : const Color(0xfff8f8f6))
            : theme.analogHourHand;
    final accent = theme.analogSecondHand;
    final rim = dark ? const Color(0xffbc9d78) : const Color(0xff99704e);
    final glow = dark ? const Color(0xffffbb62) : const Color(0xffef8522);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(radius / 152);
    if (inverted) {
      canvas.drawCircle(Offset.zero, 150, Paint()..color = disk);
    } else if (framed) {
      if (sun &&
          style.tickCount > 0 &&
          showMarkings &&
          drawFaceBackground &&
          theme.analogClockFace.a > 0) {
        _landscape(canvas, dark);
      }
      canvas.drawCircle(
        Offset.zero,
        sun ? 147 : 148,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = sun ? .85 : 1.05
          ..color =
              sun ? rim.withValues(alpha: .5) : ink.withValues(alpha: .85),
      );
    }
    if (showMarkings) {
      if (sun && style.tickCount > 0 && solarArc != null) {
        _sunPath(canvas, solarArc!, rim, glow);
      }
      _indices(canvas, style, ink, disc, sun);
    }
    if (showHands) {
      if (sun) {
        _taper(canvas, _hour * pi / 6, 3.9, 72, ink);
        _taper(canvas, _minute * pi / 30, 2.25, 106, theme.analogMinuteHand);
      } else {
        _baton(canvas, _hour * pi / 6, disc ? 68 : 73, disc ? 9.6 : 5.8, ink);
        _baton(
          canvas,
          _minute * pi / 30,
          disc ? 105 : 109,
          disc ? 4.1 : 2.45,
          inverted ? ink : theme.analogMinuteHand,
        );
      }
      if (showSecondsHand) {
        final tip = Offset.fromDirection(_second * pi / 30 - pi / 2);
        if (!disc) {
          canvas.drawLine(
            tip * -19,
            tip * (sun ? 131 : 134),
            Paint()
              ..color = accent
              ..strokeWidth = 1.25,
          );
        }
        if (!sun) {
          canvas.drawCircle(
            tip * (disc ? 117 : 133),
            disc ? 4.9 : 2.3,
            Paint()..color = disc ? ink : accent,
          );
        }
      }
      canvas.drawCircle(Offset.zero, disc ? 6 : 5.5, Paint()..color = ink);
      canvas.drawCircle(
        Offset.zero,
        disc ? 2 : 2.65,
        Paint()
          ..color =
              disc
                  ? (inverted ? disk : theme.analogClockFace)
                  : (sun ? glow : accent),
      );
    }
    canvas.restore();
  }

  void _baton(
    Canvas canvas,
    double angle,
    double length,
    double width,
    Color color,
  ) {
    canvas.drawLine(
      Offset.zero,
      Offset.fromDirection(angle - pi / 2, length),
      Paint()
        ..color = color
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width,
    );
  }

  void _taper(
    Canvas canvas,
    double angle,
    double width,
    double length,
    Color color,
  ) {
    canvas.save();
    canvas.rotate(angle);
    canvas.drawPath(
      Path()
        ..moveTo(-width, 0)
        ..lineTo(-width * .72, -length)
        ..quadraticBezierTo(0, -length - 13, width * .72, -length)
        ..lineTo(width, 0)
        ..close(),
      Paint()..color = color,
    );
    canvas.restore();
  }

  void _indices(
    Canvas canvas,
    ClockFaceStyle style,
    Color ink,
    bool disc,
    bool sun,
  ) {
    if (style.tickCount == 0) return;
    final paint = Paint()..color = ink;
    final count = style.tickCount;
    // The default disc adds a dotted rim between its four quarter batons.
    if (disc && style == ClockFaceStyle.framedQuarterTicks) {
      for (var i = 1; i < 12; i++) {
        if (i % 3 != 0) {
          canvas.drawCircle(Offset.fromDirection(i * pi / 6, 132), 1.85, paint);
        }
      }
    }
    for (var i = 0; i < count; i++) {
      final unit = Offset.fromDirection(2 * pi * i / count - pi / 2);
      final quarter = i * 4 % count == 0;
      final hour = i * 12 % count == 0;
      if (disc && hour && !quarter) {
        canvas.drawCircle(unit * 132, 1.85, paint);
      } else {
        final end = quarter ? (sun ? 127.0 : 123.0) : (hour ? 128.0 : 133.0);
        paint.strokeWidth = quarter ? (disc ? 3.6 : 2.1) : (hour ? 1.6 : .9);
        canvas.drawLine(unit * 137, unit * end, paint);
      }
    }
    for (var i = 0; i < style.numberCount; i++) {
      final hour = i * 12 ~/ style.numberCount;
      final text = TextPainter(
        text: TextSpan(
          text: _hourLabel(hour),
          style: TextStyle(
            color: ink,
            fontFamily: displayFontFamily,
            fontSize: 16,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        Offset.fromDirection(hour * pi / 6 - pi / 2, 108) -
            Offset(text.width / 2, text.height / 2),
      );
      text.dispose();
    }
  }

  void _landscape(Canvas canvas, bool dark) {
    canvas.save();
    const bounds = Rect.fromLTRB(-147, -147, 147, 147);
    canvas.clipPath(Path()..addOval(bounds));
    final sky =
        dark
            ? const [
              Color(0xff211f1e),
              Color(0xff312923),
              Color(0xff443023),
              Color(0xff29231f),
            ]
            : const [
              Color(0xfffcf9f1),
              Color(0xfffff5dc),
              Color(0xffffdfab),
              Color(0xfffff4de),
            ];
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = ui.Gradient.linear(
          bounds.topCenter,
          bounds.bottomCenter,
          sky,
          const [0, 1 / 3, 2 / 3, 1],
        ),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-162, 53)
        ..quadraticBezierTo(-105, 23, -55, 46)
        ..quadraticBezierTo(-5, 69, 48, 41)
        ..quadraticBezierTo(101, 13, 165, 34)
        ..lineTo(165, 160)
        ..lineTo(-165, 160)
        ..close(),
      Paint()..color = dark ? const Color(0xff443229) : const Color(0xffefcb9d),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-165, 28)
        ..quadraticBezierTo(-70, 46, 8, 68)
        ..quadraticBezierTo(86, 90, 165, 29)
        ..lineTo(165, 160)
        ..lineTo(-165, 160)
        ..close(),
      Paint()..color = dark ? const Color(0xff362a25) : const Color(0xfff3d9b6),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-160, 79)
        ..quadraticBezierTo(-104, 90, -18, 66)
        ..quadraticBezierTo(68, 42, 165, 54)
        ..lineTo(165, 162)
        ..lineTo(-165, 162)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 50),
          bounds.bottomCenter,
          dark
              ? const [Color(0xff211d1b), Color(0xff191818)]
              : const [Color(0xfff5dfc2), Color(0xfff8f2e7)],
        ),
    );
    canvas.restore();
  }

  void _sunPath(Canvas canvas, SolarArc arc, Color rim, Color glow) {
    final limit = arc.limit;
    if (limit == 0) return;
    // Project the visible hour-angle span across the dial and solar altitude
    // above the horizon vertically. Midnight sun traces a closed loop.
    final sweep = solarArcSweep(limit);
    Offset point(double angle) => Offset(
      128 * sin(angle / limit * sweep),
      32 - 132 * (arc.altitudeSine(angle) - SolarArc.horizonSine),
    );
    final path = Path();
    for (var i = 0; i <= 80; i++) {
      final p = point(limit * (i / 40 - 1));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = rim.withValues(alpha: .55)
        ..strokeWidth = 1,
    );
    if (arc.visible) {
      final sun = point(arc.hourAngle);
      canvas.drawCircle(sun, 15, Paint()..color = glow.withValues(alpha: .16));
      canvas.drawCircle(sun, 9.3, Paint()..color = glow);
    }
  }
}
