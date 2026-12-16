// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math';
import 'package:flutter/material.dart';

class StarryTexturePainter extends CustomPainter {
  final Color baseColor;
  final Color starColor;

  StarryTexturePainter({
    this.baseColor = const Color(0xFF0D1B2A), // Deep Blue
    this.starColor = const Color(0xFFFFFFFF), // White
  });

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(123); // Fixed seed

    // Draw base background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = baseColor,
    );

    final paint = Paint()..color = starColor;

    // Draw stars
    for (var i = 0; i < 100; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final radius = random.nextDouble() * 1.5;
      final opacity = random.nextDouble();

      paint.color = starColor.withOpacity(opacity);
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
    
    // Draw some "nebula" clouds using gradients
    // (Simplified as large faint circles)
    final nebulaPaint = Paint()
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 40);
      
    nebulaPaint.color = Colors.purple.withOpacity(0.1);
    canvas.drawCircle(Offset(size.width * 0.2, size.height * 0.3), 100, nebulaPaint);
    
    nebulaPaint.color = Colors.blue.withOpacity(0.1);
    canvas.drawCircle(Offset(size.width * 0.8, size.height * 0.7), 120, nebulaPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
