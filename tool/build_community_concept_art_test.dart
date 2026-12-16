// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// See licenses/Lampetia-artwork.txt for the rendered artwork. Reconstructs the
// plain watch materials in Metropolis A and Cyberpunk concept 01; no dial marks,
// numerals, hands, raster tracing or external assets are embedded here.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 1024;
const _center = Offset(512, 512);

Path _annulus(double outer, double inner) => Path.combine(
  PathOperation.difference,
  Path()..addOval(Rect.fromCircle(center: _center, radius: outer)),
  Path()..addOval(Rect.fromCircle(center: _center, radius: inner)),
);

Future<Uint8List> _bezel(bool carbon) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final outer = carbon ? 482.0 : 474.0;
  final inner = carbon ? 446.0 : 452.0;
  final ring = _annulus(outer, inner);
  final tones =
      carbon
          ? const [
            Color(0xFF0B1019),
            Color(0xFF434A59),
            Color(0xFF151B27),
            Color(0xFF4D5060),
            Color(0xFF101620),
          ]
          : const [
            Color(0xFF171F2B),
            Color(0xFFD8E0E7),
            Color(0xFF4B5968),
            Color(0xFFB7C2CC),
            Color(0xFF26323F),
          ];
  canvas.drawPath(
    ring,
    Paint()
      ..shader = ui.Gradient.sweep(_center, tones, const [0, .25, .5, .75, 1]),
  );
  canvas.save();
  canvas.clipPath(ring);
  if (carbon) {
    // Fine diagonal material weave is confined to the carbon band.
    for (var x = -1024.0; x <= 2048; x += 10) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + 1024, 1024),
        Paint()
          ..color = const Color(0x55333C4A)
          ..strokeWidth = 2,
      );
      canvas.drawLine(
        Offset(x + 1024, 0),
        Offset(x, 1024),
        Paint()
          ..color = const Color(0x33070B12)
          ..strokeWidth = 2,
      );
    }
    final arc = Rect.fromCircle(center: _center, radius: 463);
    for (final (start, sweep, color) in const [
      (-2.75, .65, Color(0xFF38F5FF)),
      (.25, .64, Color(0xFFFF39C8)),
    ]) {
      canvas.drawArc(
        arc,
        start,
        sweep,
        false,
        Paint()
          ..color = color.withValues(alpha: .35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      canvas.drawArc(
        arc,
        start,
        sweep,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  } else {
    canvas.drawCircle(
      _center,
      inner + 1.5,
      Paint()
        ..color = const Color(0xFF42E2EF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    // Subtle brushed machining follows the band; it is not a marker track.
    for (var radius = inner + 5; radius < outer - 3; radius += 2.7) {
      canvas.drawCircle(
        _center,
        radius,
        Paint()
          ..color = const Color(0x228FA5B6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .45,
      );
    }
  }
  canvas.restore();
  for (final (radius, color) in [
    (outer - .8, const Color(0xBBD9E2E9)),
    (inner + .7, const Color(0xCC050B13)),
  ]) {
    canvas.drawCircle(
      _center,
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(_size, _size);
  final bytes =
      (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
  image.dispose();
  picture.dispose();
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (suffix, carbon) in const [
    ('urban_precision', false),
    ('cyberpunk_smooth', true),
  ]) {
    test(
      'author $suffix transparent native bezel with a clear functional dial',
      () async {
        final bytes = await _bezel(carbon);
        expect(
          await _bezel(carbon),
          bytes,
          reason: 'Code-native art is reproducible.',
        );
        final codec = await ui.instantiateImageCodec(bytes);
        final image = (await codec.getNextFrame()).image;
        final rgba =
            (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
        var visible = 0;
        var interiorPixels = 0;
        for (var y = 0; y < _size; y++) {
          for (var x = 0; x < _size; x++) {
            final alpha = rgba[(y * _size + x) * 4 + 3];
            if (alpha != 0) visible++;
            if (math.pow(x + .5 - 512, 2) + math.pow(y + .5 - 512, 2) <
                438 * 438) {
              if (alpha != 0) interiorPixels++;
            }
          }
        }
        expect(visible / (_size * _size), inInclusiveRange(.03, .13));
        expect(
          interiorPixels,
          0,
          reason: 'No baked hands, marks, numbers or dial fill.',
        );
        image.dispose();
        codec.dispose();
        final file = File('examples/community_skin/$suffix/assets/bezel.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes);
      },
    );
  }
}
