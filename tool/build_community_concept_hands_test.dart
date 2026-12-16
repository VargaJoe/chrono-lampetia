// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// Original project-owned Canvas hand geometry, with no raster tracing or
// external assets. Sculpted, cybernetic and botanical native painter forms in
// analog_clock.dart supply the material language. Only new PNG overrides are
// authored here; package metadata and the ordinary clock pivot stay unchanged.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Family { helio, heavy, nature }

enum _Part { hour, minute, second, hub }

const _height = 1024;
const _targets = {
  _Family.helio: ['helio_sunburst'],
  _Family.heavy: ['cyberware_stencil', 'cyberware_heavy_neon'],
  _Family.nature: ['nature_naturalist'],
};
const _files = {
  _Part.hour: 'hand_hour.png',
  _Part.minute: 'hand_minute.png',
  _Part.second: 'hand_second.png',
  _Part.hub: 'center_hub.png',
};
// Exact full-image lengths in ClockPainter._drawComponents/_drawImageHand.
const _rendererLength = {_Part.hour: .48, _Part.minute: .70, _Part.second: .82};
const _reachCaps = {
  _Family.helio: {_Part.hour: .42, _Part.minute: .61, _Part.second: .65},
  _Family.heavy: {_Part.hour: .34, _Part.minute: .43, _Part.second: .45},
  _Family.nature: {_Part.hour: .44, _Part.minute: .61, _Part.second: .65},
};
// Transparent top padding shortens physical reach without moving the bottom
// center pivot or changing the supported renderer's image scaling contract.
const _sourceReach = {
  _Family.helio: {_Part.hour: 874.0, _Part.minute: 874.0, _Part.second: 804.0},
  _Family.heavy: {_Part.hour: 690.0, _Part.minute: 610.0, _Part.second: 550.0},
  _Family.nature: {_Part.hour: 914.0, _Part.minute: 874.0, _Part.second: 804.0},
};

Paint _line(Color color, double width) =>
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;

Path _lance(double reach, double half, double shoulder, double base) =>
    Path()
      ..moveTo(0, -reach)
      ..lineTo(half, -reach * shoulder)
      ..lineTo(base, 0)
      ..lineTo(-base, 0)
      ..lineTo(-half, -reach * shoulder)
      ..close();

void _sculpted(
  Canvas canvas,
  double reach,
  double half,
  Color color, {
  double shoulder = .18,
  double base = 15,
}) {
  final light = Color.lerp(color, const Color(0xFFFFF5DF), .8)!;
  final dark = Color.lerp(color, const Color(0xFF171B25), .72)!;
  final bounds = Rect.fromLTRB(-half, -reach, half, 0);
  final outline = _lance(reach, half, shoulder, base);
  canvas.drawPath(outline, Paint()..color = color);
  canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(-base, 0)
      ..lineTo(-half, -reach * shoulder)
      ..lineTo(0, -reach)
      ..close(),
    Paint()
      ..shader = LinearGradient(
        colors: [light, color],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(bounds),
  );
  canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(0, -reach)
      ..lineTo(half, -reach * shoulder)
      ..lineTo(base, 0)
      ..close(),
    Paint()
      ..shader = LinearGradient(
        colors: [color, dark],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(bounds),
  );
  canvas.drawPath(outline, _line(dark, 2));
  canvas.drawLine(Offset.zero, Offset(0, -reach + 4), _line(light, 2.6));
}

void _mechanical(Canvas canvas, double reach, bool hour) {
  final half = hour ? 62.0 : 27.0;
  _sculpted(
    canvas,
    reach,
    half,
    const Color(0xFF9BAFBE),
    shoulder: hour ? .55 : .2,
    base: hour ? 22 : 12,
  );
  if (hour) {
    final joint = Offset(0, -reach * .36);
    canvas.drawLine(
      joint + const Offset(-30, 7),
      joint + const Offset(30, -7),
      _line(const Color(0xFF263340), 7),
    );
    canvas.drawCircle(joint, 20, Paint()..color = const Color(0xFF263340));
    canvas.drawCircle(joint, 11, Paint()..color = const Color(0xFFC6D3DE));
    canvas.drawCircle(joint, 4, Paint()..color = const Color(0xFF5B7181));
    final start = Offset(-10, -reach * .57);
    final end = Offset(-5, -reach * .82);
    canvas.drawLine(start, end, _line(const Color(0xFF263340), 10));
    canvas.drawLine(start, end, _line(const Color(0xFF5EF5FB), 3.5));
  } else {
    canvas.save();
    canvas.clipPath(_lance(reach, half, .2, 12));
    canvas.drawLine(
      Offset(0, -reach * .08),
      Offset(0, -reach * .94),
      _line(const Color(0x7738F5FF), 22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawLine(
      Offset(0, -reach * .08),
      Offset(0, -reach * .94),
      _line(const Color(0xFF38F5FF), 10),
    );
    canvas.drawLine(
      Offset(-2, -reach * .08),
      Offset(-2, -reach * .94),
      _line(const Color(0xFFD7FFFD), 2.5),
    );
    canvas.restore();
  }
}

void _wood(Canvas canvas, double reach, bool hour) {
  final half = hour ? 21.0 : 16.0;
  final stem =
      Path()
        ..moveTo(-half, 0)
        ..cubicTo(-half * 1.35, -reach * .3, -half * .7, -reach * .7, 0, -reach)
        ..cubicTo(half * .6, -reach * .7, half * 1.15, -reach * .3, half, 0)
        ..close();
  final bounds = Rect.fromLTRB(-70, -reach, 70, 0);
  final wood =
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFF2CB), Color(0xFFE5CA91), Color(0xFF987249)],
          stops: [0, .52, 1],
        ).createShader(bounds);
  canvas.drawPath(stem, wood);
  canvas.drawPath(stem, _line(const Color(0xFF876443), 1.7));
  canvas.drawLine(
    Offset(-2, 0),
    Offset(-2, -reach * .95),
    _line(const Color(0xFFFAE9BC), 2.2),
  );
  canvas.drawPath(
    Path()
      ..moveTo(7, 0)
      ..cubicTo(11, -reach * .28, 5, -reach * .55, 3, -reach * .8),
    _line(const Color(0x66805A34), 1.5),
  );
  if (!hour) return;
  final root = reach * .55;
  final leafLength = reach - root;
  final leaf =
      Path()
        ..moveTo(0, -root)
        ..cubicTo(
          -72,
          -root - leafLength * .28,
          -68,
          -root - leafLength * .73,
          0,
          -reach,
        )
        ..cubicTo(
          68,
          -root - leafLength * .73,
          72,
          -root - leafLength * .28,
          0,
          -root,
        )
        ..close();
  canvas.drawPath(leaf, wood);
  canvas.drawPath(leaf, _line(const Color(0xFF987249), 2));
  canvas.drawLine(
    Offset(0, -root),
    Offset(0, -reach + 7),
    _line(const Color(0xFFB18A54), 2.2),
  );
  for (final t in [.23, .4, .57]) {
    for (final side in [-1, 1]) {
      canvas.drawLine(
        Offset(0, -root - leafLength * t),
        Offset(side * 31, -root - leafLength * (t + .16)),
        _line(const Color(0x99AD8751), 1.8),
      );
    }
  }
}

void _seconds(Canvas canvas, double reach, _Family family) {
  final color = switch (family) {
    _Family.helio => const Color(0xFFF4C75F),
    _Family.heavy => const Color(0xFFFF4FC8),
    _Family.nature => const Color(0xFFEAD3A0),
  };
  final edge = Color.lerp(color, const Color(0xFF25232A), .65)!;
  final path =
      Path()
        ..moveTo(0, -reach)
        ..lineTo(5, -reach + 26)
        ..lineTo(5, 0)
        ..lineTo(-5, 0)
        ..lineTo(-5, -reach + 26)
        ..close();
  canvas.drawPath(path, Paint()..color = color);
  canvas.drawPath(path, _line(edge, 1.5));
  canvas.drawLine(
    const Offset(-1, 0),
    Offset(-1, -reach + 14),
    _line(Color.lerp(color, const Color(0xFFFFFAE4), .7)!, 1.8),
  );
}

void _hub(Canvas canvas, _Family family) {
  const center = Offset(128, 128);
  final tones = switch (family) {
    _Family.helio => const [
      Color(0xFFFFF3D2),
      Color(0xFFE5B85D),
      Color(0xFF92591C),
    ],
    _Family.heavy => const [
      Color(0xFFCBD9E2),
      Color(0xFF6A8297),
      Color(0xFF172333),
    ],
    _Family.nature => const [
      Color(0xFFFFEDC4),
      Color(0xFFDDC091),
      Color(0xFF997247),
    ],
  };
  canvas.drawCircle(
    center,
    107,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.4, -.45),
        radius: 1.2,
        colors: tones,
        stops: const [0, .5, 1],
      ).createShader(Rect.fromCircle(center: center, radius: 107)),
  );
  canvas.drawCircle(center, 107, _line(tones.last, 3));
  if (family == _Family.heavy) {
    canvas.drawCircle(center, 86, _line(const Color(0xFF142434), 12));
    canvas.drawCircle(center, 65, _line(const Color(0xFF51E8EE), 5));
    canvas.drawCircle(center, 39, Paint()..color = const Color(0xFF26394A));
    canvas.drawCircle(center, 21, Paint()..color = const Color(0xFF9FB6C7));
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final bolt = center + Offset(math.cos(a), math.sin(a)) * 85;
      canvas.drawCircle(bolt, 6, Paint()..color = const Color(0xFFCBD9E2));
      canvas.drawLine(
        bolt + const Offset(-3, 0),
        bolt + const Offset(3, 0),
        _line(const Color(0xFF26394A), 1.8),
      );
    }
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 97),
      .3,
      1.3,
      false,
      _line(const Color(0xFFFF4FC8), 3),
    );
  } else if (family == _Family.nature) {
    for (final radius in [49.0, 79.0, 96.0]) {
      canvas.drawCircle(center, radius, _line(const Color(0x77936D41), 2.2));
    }
    canvas.drawCircle(center, 17, Paint()..color = const Color(0xFFB99765));
  } else {
    canvas.drawCircle(center, 89, _line(const Color(0xCCFFE6AA), 2.5));
    canvas.drawCircle(center, 26, Paint()..color = const Color(0xFFEEC574));
    canvas.drawCircle(center, 26, _line(const Color(0xFFA97A30), 1.8));
  }
}

Future<Uint8List> _render(_Family family, _Part part) async {
  final width = part == _Part.second ? 128 : 256;
  final height = part == _Part.hub ? 256 : _height;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (part == _Part.hub) {
    _hub(canvas, family);
  } else {
    canvas.translate(width / 2, height.toDouble());
    final reach = _sourceReach[family]![part]!;
    if (part == _Part.second) {
      _seconds(canvas, reach, family);
    } else if (family == _Family.helio) {
      _sculpted(
        canvas,
        reach,
        part == _Part.hour ? 62 : 32,
        const Color(0xFFD6A548),
        base: part == _Part.hour ? 22 : 12,
      );
    } else if (family == _Family.heavy) {
      _mechanical(canvas, reach, part == _Part.hour);
    } else {
      _wood(canvas, reach, part == _Part.hour);
    }
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final bytes =
      (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
  image.dispose();
  picture.dispose();
  return bytes;
}

Future<void> _prove(Uint8List png, _Family family, _Part part) async {
  final codec = await ui.instantiateImageCodec(png);
  expect(codec.frameCount, 1);
  final image = (await codec.getNextFrame()).image;
  final width = image.width, height = image.height;
  expect(width, part == _Part.second ? 128 : 256);
  expect(height, part == _Part.hub ? 256 : _height);
  final rgba =
      (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
  image.dispose();
  codec.dispose();
  int alpha(int x, int y) => rgba[(y * width + x) * 4 + 3];
  final pivotX = width / 2,
      pivotY = part == _Part.hub ? height / 2 : height.toDouble();
  var furthest = 0.0, alphaSum = 0.0, weightedX = 0.0, weightedY = 0.0;
  var visible = 0, firstY = height;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final a = alpha(x, y);
      if (a == 0) continue;
      visible++;
      firstY = math.min(firstY, y);
      // Farthest pixel CORNER encloses all partial alpha, including the
      // width and antialias fringe; rotation preserves this radial distance.
      final dx = math.max((x - pivotX).abs(), (x + 1 - pivotX).abs());
      final dy = math.max((y - pivotY).abs(), (y + 1 - pivotY).abs());
      furthest = math.max(furthest, math.sqrt(dx * dx + dy * dy));
      alphaSum += a;
      weightedX += (x + .5) * a;
      weightedY += (y + .5) * a;
    }
  }
  expect(visible, greaterThan(500));
  if (part == _Part.hub) {
    expect(weightedX / alphaSum, closeTo(128, .05));
    expect(weightedY / alphaSum, closeTo(128, .05));
    expect(alpha(127, 127), 255);
    expect(furthest / height * .12, lessThan(.06));
  } else {
    final reach = furthest / height * _rendererLength[part]!;
    final cap = _reachCaps[family]![part]!;
    expect(
      reach,
      lessThanOrEqualTo(cap),
      reason:
          '${family.name} ${part.name} must clear bezel metal at EVERY angle.',
    );
    expect(reach, greaterThan(cap * .85));
    expect(
      firstY,
      greaterThan(90),
      reason: 'Reach is controlled by real top alpha padding.',
    );
    expect(alpha(width ~/ 2 - 1, height - 1), greaterThan(200));
    expect(alpha(width ~/ 2, height - 1), greaterThan(200));
    final bottom = [
      for (var x = 0; x < width; x++)
        if (alpha(x, height - 1) != 0) x,
    ];
    expect(
      (bottom.first + bottom.last + 1) / 2,
      closeTo(pivotX, .75),
      reason: 'The hand reaches the exact source bottom-center pivot.',
    );
    // ignore: avoid_print
    print(
      '${family.name}.${part.name}: physical alpha reach ${reach.toStringAsFixed(6)}R <= $cap R',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final family in _Family.values) {
    test('author and prove ${family.name} bottom-center hand family', () async {
      for (final part in _Part.values) {
        final bytes = await _render(family, part);
        expect(
          await _render(family, part),
          bytes,
          reason: 'Original native Canvas authoring must rerender identically.',
        );
        await _prove(bytes, family, part);
        for (final target in _targets[family]!) {
          final file = File(
            'examples/community_skin/$target/assets/${_files[part]}',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes);
        }
        if (family == _Family.heavy) {
          final copies = [
            for (final target in _targets[family]!)
              File(
                'examples/community_skin/$target/assets/${_files[part]}',
              ).readAsBytesSync(),
          ];
          expect(
            copies[0],
            copies[1],
            reason: 'Both heavy packages share byte-identical hand/hub art.',
          );
        }
      }
    });
  }
}
