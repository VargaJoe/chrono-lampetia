// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math';
import 'package:flutter/material.dart';

class WoodTexturePainter extends CustomPainter {
  final Color baseColor;
  final Color grainColor;

  WoodTexturePainter({
    this.baseColor = const Color(0xFF8D6E63), // Brown 400
    this.grainColor = const Color(0xFF5D4037), // Brown 700
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.stroke;
    final random = Random(42); // Fixed seed for consistent texture

    // Draw base background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = baseColor,
    );

    // Draw wood grain
    paint.color = grainColor.withOpacity(0.3);
    paint.strokeWidth = 2.0;

    const int numGrains = 20;
    for (var i = 0; i < numGrains; i++) {
      final path = Path();
      // Evenly spaced with slight random variation for natural look
      var baseY = (i + 0.5) * (size.height / numGrains);
      var startY = baseY + (random.nextDouble() - 0.5) * 10;  // Add jitter
      path.moveTo(0, startY);

      var currentX = 0.0;
      var currentY = startY;

      while (currentX < size.width) {
        currentX += random.nextDouble() * 50 + 20;
        currentY += (random.nextDouble() - 0.5) * 5;  // Moderate bend
        path.quadraticBezierTo(
          currentX - 10, currentY + (random.nextDouble() - 0.5) * 5,  // Matching bend
          currentX, currentY,
        );
      }

      canvas.drawPath(path, paint);
    }

    // Draw knots (disabled)
    /*
    paint.style = PaintingStyle.fill;
    for (var i = 0; i < 5; i++) {
      final cx = random.nextDouble() * size.width;
      final cy = random.nextDouble() * size.height;
      final radius = random.nextDouble() * 10 + 5;
      
      // Draw knot rings
      for (var r = radius; r > 0; r -= 2) {
        paint.color = grainColor.withOpacity(0.4);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy), width: r * 3, height: r),
          paint,
        );
      }
    }
    */
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
