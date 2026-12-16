// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// Review-only composition, not a new production layout or installed skin.
// flutter test --no-pub tool/capture_cody_photo_clock_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';

const _green = Color(0xFF29473D);
const _brass = Color(0xFFB18B51);
const _cream = Color(0xFFFFF8E9);
const _ink = Color(0xFF253B32);
const _theme = ClockTheme(
  analogClockFace: Color(0xF2FFF8E9),
  analogClockBorder: _brass,
  analogClockBorderWidth: 1.25,
  analogHourHand: _green,
  analogMinuteHand: _green,
  analogSecondHand: _brass,
  analogClockNumbers: _green,
  analogClockTicks: _green,
  digitalBackground: Colors.transparent,
  digitalForeground: _cream,
  digitalBorder: Colors.transparent,
  solarTimeBackground: Colors.transparent,
  solarTimeForeground: _cream,
  solarTimeAccent: _brass,
);
final _time = DateTime.utc(2026, 11, 17, 10, 10, 37);
final _out = Directory('docs/design/cody');

void _text(
  Canvas c,
  String text,
  Offset at,
  double size,
  Color color, {
  String family = 'Figtree',
  FontWeight weight = FontWeight.w400,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: family,
        fontSize: size,
        color: color,
        fontWeight: weight,
        fontVariations:
            family == 'Fraunces'
                ? [
                  ui.FontVariation('wght', 400),
                  ui.FontVariation('opsz', size),
                ]
                : null,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(c, at);
  painter.dispose();
}

void _dial(Canvas canvas, Rect rect, {String face = 'framedQuarterTicks'}) {
  canvas.save();
  canvas.translate(rect.left, rect.top);
  ClockPainter(
    time: _time,
    theme: _theme,
    clockFace: face,
    handStyle: 'eyelet',
    displayFontFamily: 'Fraunces',
    glowMaxOpacity: 0,
    showHands: true,
    showSecondsHand: true,
  ).paint(canvas, rect.size);
  canvas.restore();
}

void _glass(Canvas c, Rect r) {
  c.drawRRect(
    RRect.fromRectAndRadius(
      r.shift(const Offset(0, 2)),
      const Radius.circular(14),
    ),
    Paint()
      ..color = const Color(0x1F000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
  );
  c.drawRRect(
    RRect.fromRectAndRadius(r, const Radius.circular(14)),
    Paint()..color = const Color(0xCC29473D),
  );
  c.drawRRect(
    RRect.fromRectAndRadius(r, const Radius.circular(14)),
    Paint()
      ..color = const Color(0x99D8BD8A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .65,
  );
}

Future<ui.Image> _compose(ui.Image photo, bool digital) async {
  const width = 460.0, height = 690.0;
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder);
  // Exact full source rectangle: no generated replacement, retouch or crop.
  c.drawImageRect(
    photo,
    Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
    const Rect.fromLTWH(0, 0, width, height),
    Paint(),
  );
  if (digital) {
    _glass(c, const Rect.fromLTWH(18, 32, 216, 92));
    _text(c, '10:10:37', const Offset(30, 40), 43, _cream, family: 'Fraunces');
    _text(c, 'SOLAR TIME', const Offset(33, 95), 9, const Color(0xFFE4D8BF));
  } else {
    _dial(c, const Rect.fromLTWH(18, 28, 132, 132));
    _glass(c, const Rect.fromLTWH(18, 166, 154, 42));
    _text(c, '10:10:37', const Offset(28, 168), 24, _cream, family: 'Fraunces');
    _text(c, 'SOLAR TIME', const Offset(29, 196), 6.5, const Color(0xFFE4D8BF));
  }
  final picture = recorder.endRecording();
  final result = await picture.toImage(460, 690);
  picture.dispose();
  return result;
}

Future<void> _save(ui.Image image, String name) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('${_out.path}/$name.png').writeAsBytes(data!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'render personal-photo clock proposal using the production painter',
    () async {
      await _out.create(recursive: true);
      for (final entry
          in {
            'Fraunces': 'Fraunces-VF.ttf',
            'Figtree': 'Figtree-Regular.ttf',
          }.entries) {
        await (FontLoader(entry.key)..addFont(
          File(
            'assets/fonts/${entry.value}',
          ).readAsBytes().then(ByteData.sublistView),
        )).load();
      }
      final codec = await ui.instantiateImageCodec(
        await File('${_out.path}/cody-and-poodle-photo-01.png').readAsBytes(),
      );
      final photo = (await codec.getNextFrame()).image;
      codec.dispose();
      final analog = await _compose(photo, false);
      final digital = await _compose(photo, true);
      await _save(analog, 'photo-clock-analog-01');
      await _save(digital, 'photo-clock-digital-01');

      final recorder = ui.PictureRecorder();
      final c = Canvas(recorder)
        ..drawColor(const Color(0xFFF1EDE5), BlendMode.src);
      _text(
        c,
        'Egy közös séta',
        const Offset(36, 24),
        36,
        _ink,
        family: 'Fraunces',
      );
      _text(
        c,
        'Fotóra illesztett óra · elrendezési javaslat',
        const Offset(38, 70),
        15,
        const Color(0xFF67746B),
      );
      const top = 136.0;
      for (final entry in [
        (analog, 36.0, 'ANALÓG'),
        (digital, 532.0, 'DIGITÁLIS'),
      ]) {
        _text(
          c,
          entry.$3,
          Offset(entry.$2, 108),
          12,
          _ink,
          weight: FontWeight.w600,
        );
        c.save();
        c.clipRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(entry.$2, top, 460, 690),
            const Radius.circular(16),
          ),
        );
        c.drawImage(entry.$1, Offset(entry.$2, top), Paint());
        c.restore();
      }
      _text(
        c,
        'AZ ÓRALAP',
        const Offset(1030, 108),
        12,
        _ink,
        weight: FontWeight.w600,
      );
      _dial(c, const Rect.fromLTWH(1020, 154, 250, 250));
      _text(c, 'Levélzöld mutatók', const Offset(1030, 442), 16, _ink);
      _text(c, 'Borostyán részletek', const Offset(1030, 474), 16, _ink);
      _text(c, 'Finom, világos számlap', const Offset(1030, 506), 16, _ink);
      for (var i = 0; i < 3; i++) {
        c.drawCircle(
          Offset(1048 + i * 76, 582),
          23,
          Paint()..color = [_green, _cream, _brass][i],
        );
      }
      _text(
        c,
        'Az eredeti fotó változatlan.',
        const Offset(1030, 650),
        14,
        _ink,
      );
      _text(
        c,
        'Az arcokat szabadon hagyja.',
        const Offset(1030, 678),
        14,
        _ink,
      );
      _text(
        c,
        'Két megjelenítési mód, ugyanazzal az emlékfotóval.',
        const Offset(38, 851),
        17,
        _ink,
      );
      _text(
        c,
        'A sarokba helyezés új fotós elrendezési terv; még nem kész alkalmazásképernyő.',
        const Offset(38, 886),
        12,
        const Color(0xFF67746B),
      );
      final picture = recorder.endRecording();
      final board = await picture.toImage(1310, 930);
      picture.dispose();
      await _save(board, 'photo-clock-concept-01');
      board.dispose();
      analog.dispose();
      digital.dispose();
      photo.dispose();
    },
  );
}
