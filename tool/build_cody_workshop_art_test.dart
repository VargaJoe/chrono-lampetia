// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// See licenses/Lampetia-artwork.txt for the rendered artwork.
// Reconstructs the materials and motifs of the preserved Gondolatműhely board.
// Backgrounds contain no clock; the transparent bezel contains no dial marks.
// Run: flutter test tool/build_cody_workshop_art_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _output = 'examples/community_skin/cody_workshop/assets';
const _petrol = Color(0xFF16494A);
const _ink = Color(0xFF0C3035);
const _cream = Color(0xFFF7EBD1);
const _brass = Color(0xFFC29A59);
const _amber = Color(0xFFDA941F);
const _center = Offset(512, 512);

Paint _fill(Color color) => Paint()..color = color;
Paint _stroke(Color color, double width) =>
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

void _dotted(
  Canvas canvas,
  Path path,
  Color color,
  double spacing,
  double size,
) {
  for (final metric in path.computeMetrics()) {
    for (var distance = 0.0; distance < metric.length; distance += spacing) {
      final tangent = metric.getTangentForOffset(distance)!;
      canvas.drawCircle(tangent.position, size, _fill(color));
    }
  }
}

void _leaf(Canvas canvas, Offset base, Offset tip, double width, bool night) {
  final delta = tip - base;
  final normal = Offset(-delta.dy, delta.dx) / delta.distance;
  final leaf =
      Path()
        ..moveTo(base.dx, base.dy)
        ..cubicTo(
          (base + delta * .25 + normal * width).dx,
          (base + delta * .25 + normal * width).dy,
          (base + delta * .7 + normal * width * .8).dx,
          (base + delta * .7 + normal * width * .8).dy,
          tip.dx,
          tip.dy,
        )
        ..cubicTo(
          (base + delta * .64 - normal * width * .65).dx,
          (base + delta * .64 - normal * width * .65).dy,
          (base + delta * .18 - normal * width * .6).dx,
          (base + delta * .18 - normal * width * .6).dy,
          base.dx,
          base.dy,
        )
        ..close();
  canvas.drawPath(
    leaf,
    Paint()
      ..shader = ui.Gradient.linear(
        base - normal * width,
        tip + normal * width,
        night
            ? const [Color(0xFF143B42), Color(0xFF315A59), Color(0xFF1D454B)]
            : const [Color(0xFF687452), Color(0xFFA8AC79), Color(0xFF809265)],
        const [0, .5, 1],
      ),
  );
  final vein = (night ? const Color(0xFF82917B) : const Color(0xFF555F42))
      .withValues(alpha: .43);
  canvas.drawLine(base, tip, _stroke(vein, 1.1));
  for (final t in [.25, .43, .61, .76]) {
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        base + delta * t,
        base + delta * (t + .13) + normal * width * side * .43,
        _stroke(vein.withValues(alpha: .22), .65),
      );
    }
  }
}

void _botanical(Canvas canvas, bool night, {bool lower = false}) {
  canvas.save();
  if (lower) {
    canvas.translate(-36, 1940);
    canvas.rotate(-.14);
    canvas.scale(.79, -.79);
  }
  final stem =
      Path()
        ..moveTo(-38, 410)
        ..cubicTo(62, 323, 73, 176, 143, 95)
        ..cubicTo(192, 35, 234, 19, 289, -20);
  final branchColor = night ? const Color(0xFF567169) : const Color(0xFF82734F);
  canvas.drawPath(stem, _stroke(branchColor.withValues(alpha: .75), 4));
  for (final (base, tip, width) in const [
    (Offset(29, 325), Offset(8, 224), 26.0),
    (Offset(44, 280), Offset(113, 258), 27.0),
    (Offset(61, 221), Offset(20, 138), 29.0),
    (Offset(80, 176), Offset(164, 160), 31.0),
    (Offset(111, 130), Offset(73, 45), 28.0),
    (Offset(142, 95), Offset(214, 106), 27.0),
    (Offset(188, 47), Offset(170, -30), 28.0),
    (Offset(225, 21), Offset(286, 51), 24.0),
  ]) {
    final junction = base + (tip - base) * .17;
    canvas.drawLine(base, junction, _stroke(branchColor, 1.8));
    _leaf(canvas, junction, tip, width, night);
  }
  canvas.restore();
}

Path _leftPage() =>
    Path()
      ..moveTo(130, 1712)
      ..cubicTo(268, 1641, 416, 1629, 520, 1708)
      ..cubicTo(535, 1764, 541, 1824, 550, 1884)
      ..cubicTo(443, 1847, 315, 1902, 222, 1928)
      ..close();

Path _rightPage() =>
    Path()
      ..moveTo(520, 1708)
      ..cubicTo(642, 1651, 770, 1639, 870, 1670)
      ..lineTo(954, 1858)
      ..cubicTo(804, 1826, 671, 1836, 550, 1884)
      ..cubicTo(546, 1819, 535, 1758, 520, 1708)
      ..close();

void _notebook(Canvas canvas, bool night) {
  final cover =
      Path()
        ..moveTo(113, 1718)
        ..cubicTo(273, 1648, 416, 1635, 520, 1716)
        ..cubicTo(668, 1651, 784, 1646, 884, 1678)
        ..lineTo(974, 1884)
        ..cubicTo(812, 1857, 677, 1863, 551, 1915)
        ..cubicTo(443, 1874, 309, 1930, 213, 1953)
        ..close();
  canvas.drawShadow(cover, const Color(0xAA071C1E), 17, false);
  canvas.drawPath(
    cover,
    _fill(night ? const Color(0xFF473C2B) : const Color(0xFF6D583A)),
  );
  canvas.drawPath(cover, _stroke(const Color(0xFFB59158), 2));
  final left = _leftPage(), right = _rightPage();
  // Each page has an independent paper light falloff into the central fold.
  for (final (page, start, end, colors) in [
    (
      left,
      const Offset(210, 1720),
      const Offset(559, 1790),
      night
          ? const [Color(0xFFCBB48A), Color(0xFFE1CCAA), Color(0xFF93734A)]
          : const [Color(0xFFEAD9B9), Color(0xFFFFF2D8), Color(0xFFBA9964)],
    ),
    (
      right,
      const Offset(535, 1800),
      const Offset(892, 1730),
      night
          ? const [Color(0xFF9B7C51), Color(0xFFD8C4A1), Color(0xFFC7B18B)]
          : const [Color(0xFFB79A6A), Color(0xFFF9EACC), Color(0xFFEAD8B7)],
    ),
  ]) {
    canvas.drawPath(
      page,
      Paint()..shader = ui.Gradient.linear(start, end, colors, const [0, .5, 1]),
    );
  }
  // Original fine fibers and pencil impressions, all clipped to paper.
  canvas.save();
  canvas.clipPath(Path.combine(PathOperation.union, left, right));
  final random = math.Random(4101);
  for (var i = 0; i < 2900; i++) {
    final p = Offset(
      125 + random.nextDouble() * 842,
      1640 + random.nextDouble() * 290,
    );
    canvas.drawLine(
      p,
      p + Offset(1 + random.nextDouble() * 4, random.nextDouble() - .5),
      _stroke(
        const Color(
          0xFF785D35,
        ).withValues(alpha: .025 + random.nextDouble() * .065),
        .7,
      ),
    );
  }
  // A dotted, open C: a thought in progress, without text or false readouts.
  final thought =
      Path()..addArc(const Rect.fromLTWH(289, 1708, 143, 119), .45, 5.25);
  _dotted(canvas, thought, _petrol.withValues(alpha: .86), 15, 2.7);
  canvas.drawCircle(const Offset(419, 1730), 4.8, _fill(_amber));
  final pencil = _stroke(const Color(0xFF8A7654).withValues(alpha: .19), 1.2);
  for (var i = 0; i < 3; i++) {
    canvas.drawPath(
      Path()
        ..moveTo(657, 1736 + 18.0 * i)
        ..cubicTo(
          711,
          1721 + 18.0 * i,
          764,
          1720 + 18.0 * i,
          806,
          1726 + 18.0 * i,
        ),
      pencil,
    );
  }
  canvas.restore();
  for (var i = 0; i < 8; i++) {
    final dy = i * 2.7;
    final edge = _stroke(
      Color.lerp(const Color(0xFFC1A278), const Color(0xFF765B38), i / 13)!,
      1.15,
    );
    canvas.drawPath(
      Path()
        ..moveTo(133 + i * 1.2, 1723 + dy)
        ..lineTo(220 + i * .8, 1930 + dy)
        ..cubicTo(331, 1898 + dy, 450, 1862 + dy, 550, 1890 + dy),
      edge,
    );
    canvas.drawPath(
      Path()
        ..moveTo(550, 1890 + dy)
        ..cubicTo(683, 1843 + dy, 821, 1840 + dy, 955 + i * 1.3, 1864 + dy),
      edge,
    );
  }
  canvas.drawPath(
    Path()
      ..moveTo(520, 1708)
      ..cubicTo(536, 1768, 541, 1833, 551, 1907),
    _stroke(const Color(0xFF6D5335).withValues(alpha: .58), 2.6),
  );
  // A narrow petrol ribbon spills from the binding.
  canvas.drawPath(
    Path()
      ..moveTo(548, 1898)
      ..lineTo(573, 1969)
      ..lineTo(582, 1958)
      ..lineTo(593, 1962)
      ..lineTo(563, 1893)
      ..close(),
    _fill(_petrol),
  );
  _deskPen(canvas);
}

void _deskPen(Canvas canvas) {
  canvas.save();
  canvas.translate(642, 1833);
  canvas.rotate(-.33);
  final shadow =
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-32, -9, 322, 28),
          const Radius.circular(14),
        ),
      );
  canvas.drawShadow(shadow, const Color(0xB00A191A), 7, false);
  final body = RRect.fromRectAndRadius(
    const Rect.fromLTWH(46, -15, 245, 30),
    const Radius.circular(14),
  );
  canvas.drawRRect(
    body,
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, -15),
        const Offset(0, 15),
        const [
          Color(0xFF0A2429),
          Color(0xFF3C6866),
          Color(0xFF12373D),
          Color(0xFF071D22),
        ],
        const [0, .28, .65, 1],
      ),
  );
  canvas.drawLine(
    const Offset(72, -10),
    const Offset(268, -10),
    _stroke(const Color(0xFF99A893).withValues(alpha: .5), 1.3),
  );
  for (final x in [53.0, 176.0, 279.0]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, -15, x == 176 ? 9 : 5, 30),
        const Radius.circular(2),
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, -15),
          const Offset(0, 15),
          const [Color(0xFF8B6530), Color(0xFFF1D59A), Color(0xFFAA7C3B)],
          const [0, .5, 1],
        ),
    );
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(205, -11, 63, 4),
      const Radius.circular(2),
    ),
    _fill(_brass),
  );
  final nib =
      Path()
        ..moveTo(-37, 0)
        ..lineTo(21, -13)
        ..lineTo(50, -9)
        ..lineTo(50, 9)
        ..lineTo(21, 13)
        ..close();
  canvas.drawPath(
    nib,
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, -15),
        const Offset(0, 15),
        const [Color(0xFF9D753D), Color(0xFFF8DFA4), Color(0xFFB38A48)],
        const [0, .5, 1],
      ),
  );
  canvas.drawPath(nib, _stroke(const Color(0xFF72532D), 1.2));
  canvas.drawLine(
    const Offset(-35, 0),
    const Offset(20, 0),
    _stroke(_ink, 1.3),
  );
  canvas.drawCircle(const Offset(20, 0), 2.5, _fill(_ink));
  canvas.restore();
}

void _decoration(Canvas canvas, bool night) {
  _botanical(canvas, night);
  _botanical(canvas, night, lower: true);
  final thought =
      Path()
        ..moveTo(584, 1667)
        ..cubicTo(664, 1595, 694, 1675, 765, 1613)
        ..cubicTo(840, 1546, 870, 1652, 944, 1569)
        ..cubicTo(970, 1538, 1001, 1544, 1045, 1518);
  final color = night ? const Color(0xFFBFA879) : const Color(0xFF77805C);
  _dotted(canvas, thought, color.withValues(alpha: .75), 11.5, 1.65);
  for (final (point, radius, amber) in const [
    (Offset(656, 1638), 4.0, false),
    (Offset(777, 1603), 5.0, true),
    (Offset(929, 1584), 3.5, false),
  ]) {
    canvas.drawCircle(point, radius, _fill(amber ? _amber : color));
  }
  _notebook(canvas, night);
}

void _background(Canvas canvas, bool night) {
  const bounds = Rect.fromLTWH(0, 0, 1024, 2048);
  canvas.drawRect(
    bounds,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(.15, -.15),
        radius: 1.3,
        colors:
            night
                ? const [
                  Color(0xFF163940),
                  Color(0xFF0F2C33),
                  Color(0xFF0A2029),
                ]
                : const [
                  Color(0xFFFAF0DD),
                  Color(0xFFF1E3CB),
                  Color(0xFFDCC4A1),
                ],
        stops: const [0, .68, 1],
      ).createShader(bounds),
  );
  final random = math.Random(night ? 831 : 830);
  if (night) {
    // Fine irregular warp and weft; no regular marker-sized strokes.
    for (var x = 0.0; x < 1024; x += 3.1) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, 2048),
        _stroke(
          const Color(
            0xFF9BA58C,
          ).withValues(alpha: .013 + random.nextDouble() * .024),
          .7,
        ),
      );
    }
    for (var y = 0.0; y < 2048; y += 3.4) {
      canvas.drawLine(
        Offset(0, y),
        Offset(1024, y),
        _stroke(
          const Color(
            0xFF020E14,
          ).withValues(alpha: .045 + random.nextDouble() * .05),
          .7,
        ),
      );
    }
  }
  for (var i = 0; i < 15000; i++) {
    final p = Offset(random.nextDouble() * 1024, random.nextDouble() * 2048);
    final color = night ? const Color(0xFF8EAEAA) : const Color(0xFF856B44);
    canvas.drawLine(
      p,
      p + Offset(.3 + random.nextDouble() * 2.6, random.nextDouble() * .9),
      _stroke(color.withValues(alpha: .018 + random.nextDouble() * .04), .6),
    );
  }
  _decoration(canvas, night);
}

Path _annulus(double outer, double inner) => Path.combine(
  PathOperation.difference,
  Path()..addOval(Rect.fromCircle(center: _center, radius: outer)),
  Path()..addOval(Rect.fromCircle(center: _center, radius: inner)),
);

void _bezel(Canvas canvas) {
  final ring = _annulus(490, 416);
  canvas.drawPath(
    ring,
    Paint()
      ..shader = ui.Gradient.sweep(
        _center,
        const [
          Color(0xFF082D34),
          Color(0xFF34625E),
          Color(0xFF0D353B),
          Color(0xFF245350),
          Color(0xFF082D34),
        ],
        const [0, .25, .51, .76, 1],
      ),
  );
  for (final radius in [487.0, 420.0]) {
    canvas.drawCircle(
      _center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius == 487 ? 6 : 4
        ..shader = ui.Gradient.linear(
          const Offset(120, 100),
          const Offset(850, 950),
          const [
            Color(0xFFFFE6B1),
            Color(0xFFB28949),
            Color(0xFFE6CB91),
            Color(0xFF9A6C34),
          ],
          const [0, .33, .67, 1],
        ),
    );
  }
  canvas.drawCircle(
    _center,
    425,
    _stroke(const Color(0xFF071F26).withValues(alpha: .8), 2),
  );
  canvas.drawCircle(
    _center,
    480,
    _stroke(const Color(0xFFF1D69B).withValues(alpha: .24), 1),
  );
  // Open personal monogram, fully confined to the ring at twelve.
  canvas.drawArc(
    const Rect.fromLTWH(482, 36, 51, 51),
    .35,
    math.pi * 1.76,
    false,
    _stroke(_cream, 4.4),
  );
  canvas.drawCircle(const Offset(534, 61), 5.1, _fill(_amber));
  // The independent nameplate is an oval brass fitting, not an hour marker.
  final plate = RRect.fromRectAndRadius(
    const Rect.fromLTWH(351, 910, 322, 67),
    const Radius.circular(33.5),
  );
  canvas.drawRRect(
    plate.shift(const Offset(0, 3)),
    _fill(const Color(0x8808191C)),
  );
  canvas.drawRRect(
    plate,
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 910),
        const Offset(0, 977),
        const [Color(0xFFF7D99C), Color(0xFFCDA366), Color(0xFF9C7139)],
        const [0, .5, 1],
      ),
  );
  canvas.drawRRect(
    plate.deflate(3),
    _stroke(const Color(0xFFF9DFAB).withValues(alpha: .65), 1.2),
  );
  for (final x in [374.0, 650.0]) {
    canvas.drawCircle(Offset(x, 941), 5, _fill(const Color(0xFF916934)));
    canvas.drawCircle(Offset(x - .7, 940), 3.3, _fill(const Color(0xFFE9CA8B)));
    canvas.drawLine(
      Offset(x - 1.8, 941),
      Offset(x + 1.8, 941),
      _stroke(const Color(0xFF7E592C), 1),
    );
  }
  // Individually typeset Figtree letters follow the plate's gentle lower curve.
  const label = 'CODY / 01';
  final letters = <TextPainter>[];
  var total = 0.0;
  for (final char in label.split('')) {
    final painter = TextPainter(
      text: TextSpan(
        text: char,
        style: const TextStyle(
          fontFamily: 'CodyPlate',
          fontSize: 29,
          fontWeight: FontWeight.w500,
          color: _ink,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    letters.add(painter);
    total += painter.width + 1.8;
  }
  var x = -total / 2;
  for (final painter in letters) {
    final mid = x + painter.width / 2;
    canvas.save();
    canvas.translate(512 + mid, 944 - mid * mid / 1300);
    canvas.rotate(-mid / 650);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
    x += painter.width + 1.8;
    painter.dispose();
  }
}

void _hand(Canvas canvas, String part) {
  final width = part == 'hand_second' ? 128.0 : 256.0;
  canvas.translate(width / 2, 1024);
  if (part == 'hand_hour') {
    final shaft =
        Path()
          ..moveTo(-18, 0)
          ..lineTo(-27, -596)
          ..lineTo(27, -596)
          ..lineTo(18, 0)
          ..close();
    canvas.drawPath(
      shaft,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-30, 0),
          const Offset(30, 0),
          const [Color(0xFF4C7470), Color(0xFF15474B), Color(0xFF08292F)],
          const [0, .5, 1],
        ),
    );
    canvas.drawPath(shaft, _stroke(_cream.withValues(alpha: .78), 3));
    final nib =
        Path()
          ..moveTo(0, -913)
          ..cubicTo(-18, -843, -50, -768, -62, -695)
          ..lineTo(-27, -588)
          ..lineTo(27, -588)
          ..lineTo(62, -695)
          ..cubicTo(50, -768, 18, -843, 0, -913)
          ..close();
    canvas.drawPath(
      nib,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-64, -700),
          const Offset(64, -700),
          const [
            Color(0xFF8A622E),
            Color(0xFFF6DFA5),
            Color(0xFFD0AA65),
            Color(0xFFA3783B),
          ],
          const [0, .42, .65, 1],
        ),
    );
    canvas.drawPath(nib, _stroke(_ink, 3));
    canvas.drawLine(
      const Offset(0, -907),
      const Offset(0, -696),
      _stroke(_ink, 3),
    );
    canvas.drawCircle(const Offset(0, -689), 8, _fill(_ink));
    canvas.drawPath(
      Path()
        ..moveTo(-40, -710)
        ..quadraticBezierTo(-14, -696, -18, -626),
      _stroke(const Color(0xFF8B6838).withValues(alpha: .67), 2),
    );
    canvas.drawPath(
      Path()
        ..moveTo(40, -710)
        ..quadraticBezierTo(14, -696, 18, -626),
      _stroke(const Color(0xFF8B6838).withValues(alpha: .67), 2),
    );
  } else if (part == 'hand_minute') {
    final hand =
        Path()
          ..moveTo(0, -934)
          ..cubicTo(-27, -909, -30, -865, -26, -811)
          ..lineTo(-13, 0)
          ..lineTo(13, 0)
          ..lineTo(26, -811)
          ..cubicTo(30, -865, 27, -909, 0, -934)
          ..close();
    canvas.drawPath(hand, _fill(_petrol));
    canvas.drawPath(hand, _stroke(_brass, 3.2));
    final insert =
        Path()
          ..moveTo(0, -908)
          ..quadraticBezierTo(-13, -860, -11, -793)
          ..lineTo(-5, -95)
          ..lineTo(5, -95)
          ..lineTo(11, -793)
          ..quadraticBezierTo(13, -860, 0, -908)
          ..close();
    canvas.drawPath(insert, _fill(_cream));
    canvas.drawLine(
      const Offset(-9, -93),
      const Offset(-15, -770),
      _stroke(const Color(0xFF557E75), 1.8),
    );
  } else {
    final hand =
        Path()
          ..moveTo(0, -899)
          ..lineTo(5, -869)
          ..lineTo(5, 0)
          ..lineTo(-5, 0)
          ..lineTo(-5, -869)
          ..close();
    canvas.drawPath(hand, _fill(_amber));
    canvas.drawPath(hand, _stroke(const Color(0xFF73481B), 1.3));
    canvas.drawLine(
      const Offset(-1.1, -13),
      const Offset(-1.1, -867),
      _stroke(const Color(0xFFFFD77D), 1.7),
    );
  }
}

void _hub(Canvas canvas) {
  const center = Offset(128, 128);
  canvas.drawCircle(center, 109, _fill(_ink));
  canvas.drawCircle(
    center,
    102,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.45, -.5),
        radius: 1.15,
        colors: [Color(0xFFFFE6AA), Color(0xFFD2A966), Color(0xFF9A6F34)],
        stops: [0, .52, 1],
      ).createShader(const Rect.fromLTWH(26, 26, 204, 204)),
  );
  canvas.drawCircle(
    center,
    92,
    _stroke(const Color(0xFFFFE6AC).withValues(alpha: .55), 2.5),
  );
  canvas.drawCircle(center, 23, _fill(const Color(0xFFC4944E)));
  canvas.drawCircle(center, 23, _stroke(const Color(0xFF9E743A), 1.5));
}

Future<Uint8List> _raster(
  int width,
  int height,
  void Function(Canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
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

Future<({int width, int height, Uint8List bytes})> _pixels(
  Uint8List png,
) async {
  final codec = await ui.instantiateImageCodec(png);
  expect(codec.frameCount, 1);
  final image = (await codec.getNextFrame()).image;
  final result = (
    width: image.width,
    height: image.height,
    bytes:
        (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List(),
  );
  image.dispose();
  codec.dispose();
  return result;
}

Future<void> _save(String name, Uint8List bytes) async {
  final file = File('$_output/$name.png');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('CodyPlate')..addFont(
      Future.value(
        ByteData.sublistView(
          await File('assets/fonts/Figtree-Medium.ttf').readAsBytes(),
        ),
      ),
    );
    await loader.load();
  });

  for (final night in [false, true]) {
    test(
      'author ${night ? 'night linen' : 'day paper'} with calm live-clock zones',
      () async {
        final bytes = await _raster(
          1024,
          2048,
          (canvas) => _background(canvas, night),
        );
        final pixels = await _pixels(bytes);
        expect((pixels.width, pixels.height), (1024, 2048));
        var nonOpaque = 0;
        for (var i = 3; i < pixels.bytes.length; i += 4) {
          if (pixels.bytes[i] != 255) nonOpaque++;
        }
        expect(nonOpaque, 0, reason: 'Wallpaper must be fully opaque.');
        final overlay = await _pixels(
          await _raster(1024, 2048, (canvas) => _decoration(canvas, night)),
        );
        var middleDecoration = 0;
        for (var y = 360; y < 1440; y++) {
          for (var x = 280; x < 920; x++) {
            if (overlay.bytes[(y * 1024 + x) * 4 + 3] != 0) middleDecoration++;
          }
        }
        expect(
          middleDecoration,
          0,
          reason:
              'The active clock and readouts keep an unillustrated central field.',
        );
        final centerIndex = (880 * 1024 + 512) * 4;
        expect(
          pixels.bytes[centerIndex],
          night ? lessThan(40) : greaterThan(220),
        );
        expect(
          pixels.bytes[centerIndex + 1],
          night ? lessThan(75) : greaterThan(205),
        );
        expect(
          await _raster(1024, 2048, (canvas) => _background(canvas, night)),
          bytes,
          reason:
              'Procedural paper, cloth and illustrations rerender identically.',
        );
        await _save(night ? 'night' : 'day', bytes);
      },
    );
  }

  test(
    'author transparent personal bezel without any functional dial elements',
    () async {
      final bytes = await _raster(1024, 1024, _bezel);
      final pixels = await _pixels(bytes);
      expect((pixels.width, pixels.height), (1024, 1024));
      var visible = 0, clearInterior = 0, outerFringe = 0;
      for (var y = 0; y < 1024; y++) {
        for (var x = 0; x < 1024; x++) {
          if (pixels.bytes[(y * 1024 + x) * 4 + 3] == 0) continue;
          visible++;
          final radius = math.sqrt(
            math.pow(x + .5 - 512, 2) + math.pow(y + .5 - 512, 2),
          );
          if (radius < 390) clearInterior++;
          if (radius > 498) outerFringe++;
        }
      }
      expect(visible, inInclusiveRange(180000, 260000));
      expect(
        clearInterior,
        0,
        reason:
            'Digital widgets and all supported dials have a fully clear interior.',
      );
      expect(
        outerFringe,
        0,
        reason: 'The ring retains a safe transparent crop margin.',
      );
      expect(await _raster(1024, 1024, _bezel), bytes);
      await _save('bezel', bytes);
    },
  );

  const rendererLength = {
    'hand_hour': .48,
    'hand_minute': .70,
    'hand_second': .82,
  };
  const reachCaps = {'hand_hour': .44, 'hand_minute': .65, 'hand_second': .73};
  for (final part in [...rendererLength.keys, 'center_hub']) {
    test(
      'author and prove $part geometry and transparent pivot contract',
      () async {
        final hub = part == 'center_hub';
        final width = part == 'hand_second' ? 128 : 256;
        final height = hub ? 256 : 1024;
        void draw(Canvas canvas) {
          if (hub) {
            _hub(canvas);
          } else {
            _hand(canvas, part);
          }
        }

        final bytes = await _raster(width, height, draw);
        final pixels = await _pixels(bytes);
        expect((pixels.width, pixels.height), (width, height));
        int alpha(int x, int y) => pixels.bytes[(y * width + x) * 4 + 3];
        final px = width / 2, py = hub ? height / 2 : height.toDouble();
        var furthest = 0.0, count = 0, firstY = height;
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            if (alpha(x, y) == 0) continue;
            count++;
            firstY = math.min(firstY, y);
            final dx = math.max((x - px).abs(), (x + 1 - px).abs());
            final dy = math.max((y - py).abs(), (y + 1 - py).abs());
            furthest = math.max(furthest, math.sqrt(dx * dx + dy * dy));
          }
        }
        expect(count, greaterThan(4000));
        expect(alpha(0, 0), 0);
        expect(alpha(width - 1, height - 1), 0);
        if (hub) {
          expect(alpha(128, 128), 255);
          expect(furthest / height * .12, lessThan(.06));
        } else {
          expect(
            firstY,
            greaterThan(80),
            reason: 'Transparent top padding controls physical reach.',
          );
          final reach = furthest / height * rendererLength[part]!;
          expect(reach, lessThan(reachCaps[part]!));
          expect(reach, greaterThan(reachCaps[part]! * .95));
          expect(alpha(width ~/ 2 - 1, 1023), 255);
          expect(alpha(width ~/ 2, 1023), 255);
          final bottom = [
            for (var x = 0; x < width; x++)
              if (alpha(x, 1023) != 0) x,
          ];
          expect((bottom.first + bottom.last + 1) / 2, closeTo(px, .5));
          // No visible part can reach the bezel/plate at any clock angle.
          expect(reach, lessThan(390 / 512));
        }
        expect(await _raster(width, height, draw), bytes);
        await _save(part, bytes);
      },
    );
  }
}
