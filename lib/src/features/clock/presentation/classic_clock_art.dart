// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Native watch geometry shared by the bundled Classic and community packages.
/// All coordinates are relative to one pivot, with no baked time or indices.
class ClassicClockArt {
  static void rim(Canvas canvas, Offset center, double radius, Color metal) {
    for (final ring in [(1.0, .014), (.978, .0042), (.93, .0032)]) {
      canvas.drawCircle(
        center,
        radius * ring.$1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(.4, radius * ring.$2)
          ..color = metal.withValues(alpha: .8),
      );
    }
  }

  static void hand(
    Canvas canvas,
    Offset center,
    double angle,
    double radius,
    Color color, {
    required bool hour,
    required bool eyelet,
  }) {
    final length = radius * (hour ? .48 : .69);
    final width = radius * (hour ? .0315 : .0203);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle + math.pi / 2);
    var path =
        Path()
          ..moveTo(0, -length)
          ..lineTo(width * .55, -length * .54)
          ..quadraticBezierTo(width, -length * .3, width * .5, radius * .063)
          ..lineTo(-width * .5, radius * .063)
          ..quadraticBezierTo(-width, -length * .3, -width * .55, -length * .54)
          ..close();
    if (eyelet) {
      final pivot = Offset(0, -length * .72);
      path = Path.combine(
        PathOperation.union,
        path,
        Path()..addOval(Rect.fromCircle(center: pivot, radius: width * 1.25)),
      );
      // Subtract from the entire hand so a clear widget has a real open eye.
      path = Path.combine(
        PathOperation.difference,
        path,
        Path()..addOval(Rect.fromCircle(center: pivot, radius: width * .65)),
      );
    }
    canvas.drawShadow(path, const Color(0x38000000), 1, true);
    canvas.drawPath(path, Paint()..color = color);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawLine(
      Offset(0, -length * .88),
      Offset(0, radius * .028),
      Paint()
        ..color = Color.lerp(color, Colors.white, .45)!
        ..strokeWidth = math.max(.4, radius * .005),
    );
    canvas.restore();
    canvas.restore();
  }

  static void seconds(
    Canvas canvas,
    Offset center,
    double angle,
    double radius,
    Color color,
  ) {
    final direction = Offset(math.cos(angle), math.sin(angle));
    canvas.drawLine(
      center - direction * radius * .133,
      center + direction * radius * .80,
      Paint()
        ..color = color
        ..strokeWidth = math.max(.6, radius * .0056),
    );
  }

  static void hub(
    Canvas canvas,
    Offset center,
    double radius,
    Color metal,
    Color hand,
  ) {
    canvas.drawCircle(center, radius * .028, Paint()..color = metal);
    canvas.drawCircle(center, radius * .0126, Paint()..color = hand);
  }
}
