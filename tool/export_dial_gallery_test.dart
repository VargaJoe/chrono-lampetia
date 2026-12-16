// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// Opt-in visual evidence. Run from the repository root:
// flutter test tool/export_dial_gallery_test.dart --dart-define=EXPORT_DIAL_GALLERY=true
// Writes build/dial-gallery/{light,dark}.png using decoded production skin art.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';

import '../test/helpers/m2_test_harness.dart';

void main() {
  testWidgets(
    'export the production dial preset gallery',
    (tester) async {
      await loadM2Fonts();
      await ThemeService.loadJsonSkins();
      await tester.runAsync(() async {
        final skins = [
          AppSkin.helio,
          AppSkin.natureRetreat,
          AppSkin.metropolis,
          AppSkin.cyberpunk,
        ];
        const cellWidth = 252.0;
        const rowHeight = 320.0;
        const header = 50.0;
        const clockSize = 232.0;
        final output = Directory('build/dial-gallery')
          ..createSync(recursive: true);
        for (final brightness in Brightness.values) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final imagesToDispose = <ui.Image>[];
          final textToDispose = <TextPainter>[];
          final labels = <(String, Offset)>[];
          canvas.drawColor(const Color(0xFF10141A), BlendMode.src);
          textToDispose.add(
            _text(
              canvas,
              'Solar Time · ${brightness.name} · all eight functional presets',
              const Offset(16, 10),
              22,
              cellWidth * 8 - 32,
            ),
          );
          for (var row = 0; row < skins.length; row++) {
            final skin = skins[row];
            final config = ThemeService.getSkinConfiguration(skin);
            final components = config.components;
            Future<ui.Image?> image(String? path) =>
                path == null ? Future.value() : loadImage(path);
            final atmosphere = config.atmosphere;
            final scene =
                atmosphere == null || atmosphere.isEmpty
                    ? null
                    : brightness == Brightness.light
                    ? atmosphere['noon'] ??
                        atmosphere['dusk'] ??
                        atmosphere.values.first
                    : atmosphere['night'] ?? atmosphere.values.last;
            final assets = await Future.wait([
              image(components?.bezelImage),
              image(components?.hourHandImage),
              image(components?.minuteHandImage),
              image(components?.secondHandImage),
              image(components?.centerHubImage),
              image(components?.tickImage),
              image(components?.overlayImage),
              image(config.clockFaceImage),
              image(scene),
            ]);
            imagesToDispose.addAll(assets.whereType<ui.Image>());
            final faces = config.availableClockFaces;
            for (var column = 0; column < faces.length; column++) {
              final origin = Offset(
                column * cellWidth,
                header + row * rowHeight,
              );
              final sceneRect = Rect.fromLTWH(
                origin.dx + 2,
                origin.dy + 2,
                cellWidth - 4,
                252,
              );
              canvas.save();
              canvas.clipRect(sceneRect);
              if (assets[8] case final background?) {
                paintImage(
                  canvas: canvas,
                  rect: sceneRect,
                  image: background,
                  fit: BoxFit.cover,
                );
              } else {
                canvas.drawRect(
                  sceneRect,
                  Paint()..color = config.getColors(brightness).background,
                );
              }
              canvas.translate(origin.dx + 10, origin.dy + 10);
              ClockPainter(
                time: DateTime.utc(2026, 10, 24, 3, 17, 41),
                theme: ThemeService.getClockTheme(skin, brightness),
                clockFace: faces[column],
                handStyle: config.effects?.handStyle ?? 'standard',
                displayFontFamily: config.typography.displayFontFamily,
                bezelImage: assets[0],
                markingsRadius: components?.markingsRadius,
                hourHandImage: assets[1],
                minuteHandImage: assets[2],
                secondHandImage: assets[3],
                centerHubImage: assets[4],
                tickImage: assets[5],
                overlayImage: assets[6],
                clockFaceImage: assets[7],
                bezelReplacesBorder: components?.bezelImage != null,
                faceMaskTransparent: components?.faceIsTransparent ?? false,
                hourHandRotationOffsetDegrees:
                    components?.resolvedHourHandRotationOffsetDegrees ?? 0,
                minuteHandRotationOffsetDegrees:
                    components?.resolvedMinuteHandRotationOffsetDegrees ?? 0,
                secondHandRotationOffsetDegrees:
                    components?.resolvedSecondHandRotationOffsetDegrees ?? 0,
              ).paint(canvas, const Size.square(clockSize));
              canvas.restore();
              labels.add((
                '${skin.name}\n${ClockFaceStyle.parse(faces[column])!.label}',
                origin + const Offset(10, 262),
              ));
            }
          }
          // Paint labels after all asynchronous asset decoding is complete.
          for (final (label, offset) in labels) {
            textToDispose.add(_text(canvas, label, offset, 15, cellWidth - 20));
          }
          final picture = recorder.endRecording();
          final result = await picture.toImage(
            (cellWidth * 8).toInt(),
            (header + rowHeight * 4).toInt(),
          );
          final bytes = await result.toByteData(format: ui.ImageByteFormat.png);
          File(
            '${output.path}/${brightness.name}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          result.dispose();
          picture.dispose();
          for (final image in imagesToDispose) {
            image.dispose();
          }
          for (final text in textToDispose) {
            text.dispose();
          }
        }
      });
    },
    skip: !const bool.fromEnvironment('EXPORT_DIAL_GALLERY'),
  );
}

TextPainter _text(
  Canvas canvas,
  String text,
  Offset offset,
  double size,
  double width,
) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Figtree',
        fontSize: size,
        color: Colors.white,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width);
  painter.paint(canvas, offset);
  return painter;
}
