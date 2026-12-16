// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import '../../../helpers/m2_test_harness.dart';

void main() {
  setUpAll(() async {
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });

  test(
    'canonical IDs parse legacy labels and resolve against skin support',
    () {
      for (final style in ClockFaceStyle.values) {
        expect(style.name, isNot(contains(' ')));
        for (final value in [
          style.name,
          style.label,
          style.label.toLowerCase(),
          style.label.toUpperCase().replaceAll(' ', '_'),
          style.label.toLowerCase().replaceAll(' ', '-'),
        ]) {
          expect(ClockFaceStyle.parse(value), style, reason: value);
        }
      }
      expect(ClockFaceStyle.quarterTicks.name, 'quarterTicks');
      expect(ClockFaceStyle.parse(null), isNull);
      expect(ClockFaceStyle.parse('unknown'), isNull);
      for (final entry
          in {
            'empty': ClockFaceStyle.handsOnly,
            'FRAME_ONLY': ClockFaceStyle.frameAndHands,
            'Quarter-Hours': ClockFaceStyle.quarterNumbers,
          }.entries) {
        expect(ClockFaceStyle.parse(entry.key), entry.value);
        expect(
          ClockFaceStyle.resolve(
            entry.key,
            supported: ClockFaceStyle.values.map((style) => style.name),
            defaultFace: 'framedQuarterTicks',
          ),
          entry.value,
        );
      }
      const supported = ['handsOnly', 'quarterTicks'];
      expect(
        ClockFaceStyle.resolve(
          'HANDS_ONLY',
          supported: supported,
          defaultFace: 'quarterTicks',
        ),
        ClockFaceStyle.handsOnly,
      );
      expect(
        ClockFaceStyle.resolve(
          'allHours',
          supported: supported,
          defaultFace: 'Quarter Ticks',
        ),
        ClockFaceStyle.quarterTicks,
      );
      expect(
        ClockFaceStyle.resolve(
          'invalid',
          supported: supported,
          defaultFace: 'unsupported',
        ),
        ClockFaceStyle.handsOnly,
      );
      expect(
        ClockFaceStyle.resolve(
          null,
          supported: ['invalid'],
          defaultFace: 'allHours',
        ),
        ClockFaceStyle.framedQuarterTicks,
      );
    },
  );

  test('the mark contract distinguishes quarter and minute markings', () {
    expect(
      ClockFaceStyle.values.map((style) => style.name),
      isNot(
        anyOf(
          contains('empty'),
          contains('frameOnly'),
          contains('quarterHours'),
        ),
      ),
    );
    for (final style in ClockFaceStyle.values) {
      expect(
        style.showsFrame,
        ![
          ClockFaceStyle.handsOnly,
          ClockFaceStyle.quarterTicks,
          ClockFaceStyle.allTicks,
        ].contains(style),
      );
    }
    expect(ClockFaceStyle.frameAndHands.tickCount, 0);
    expect(ClockFaceStyle.quarterTicks.tickCount, 4);
    expect(ClockFaceStyle.quarterNumbers.tickCount, 4);
    for (final style in [
      ClockFaceStyle.allTicks,
      ClockFaceStyle.framedAllTicks,
      ClockFaceStyle.allHours,
      ClockFaceStyle.branded,
    ]) {
      expect(style.tickCount, 60);
    }
    expect(ClockFaceStyle.quarterNumbers.numberCount, 4);
    expect(ClockFaceStyle.framedQuarterTicks.tickCount, 4);
    expect(ClockFaceStyle.allHours.numberCount, 12);
  });

  test('optional markings radius accepts only finite normalized radii', () {
    expect(const SkinComponents().markingsRadius, isNull);
    for (final value in [
      null,
      -1,
      0,
      1.01,
      double.nan,
      double.infinity,
      double.negativeInfinity,
      'unknown',
      'NaN',
      'Infinity',
      true,
    ]) {
      expect(
        SkinComponents.fromJson({'markingsRadius': value}).markingsRadius,
        isNull,
        reason: '$value is not a finite radius in (0, 1]',
      );
    }
    for (final value in [.0001, .59, .78, 1, '0.59', '1']) {
      expect(
        SkinComponents.fromJson({'markingsRadius': value}).markingsRadius,
        double.parse('$value'),
      );
    }
  });

  for (final backend in ['standard', 'instrument', 'image']) {
    testWidgets(
      '$backend renders eight distinct unbranded variants and branded',
      (tester) async {
        final theme = ClockTheme.defaultForSkin(AppSkin.helio, false);
        final rasters = <String>{};
        for (final style in ClockFaceStyle.values) {
          final bytes = await _raster(
            tester,
            ClockPainter(
              time: _time,
              theme: theme,
              handStyle: backend,
              clockFace: style.name,
              displayFontFamily: 'Fraunces',
              glowMaxOpacity: 0,
            ),
          );
          expect(
            rasters.add(base64Encode(bytes)),
            isTrue,
            reason: '$backend ${style.name} must change actual clock pixels',
          );
          expect(
            bytes[(128 * 256 + 128) * 4 + 3],
            greaterThan(0),
            reason: '${style.name} has a center hub',
          );
          final later = await _raster(
            tester,
            ClockPainter(
              time: _time.add(
                const Duration(hours: 5, minutes: 23, seconds: 1),
              ),
              theme: theme,
              handStyle: backend,
              clockFace: style.name,
              displayFontFamily: 'Fraunces',
            ),
          );
          expect(
            _changedPixels(bytes, later, central: true),
            greaterThan(30),
            reason: '${style.name} always has functioning hands',
          );
          expect(
            _opaqueInOuterRing(bytes),
            style.showsFrame ? greaterThan(100) : 0,
            reason: '${style.name} explicitly honors frame visibility',
          );
        }
      },
    );

    testWidgets(
      '$backend paints all 60 positions rather than twelve hour marks',
      (tester) async {
        final theme = ClockTheme.defaultForSkin(AppSkin.helio, false);
        final quarter = await _raster(
          tester,
          ClockPainter(
            time: _time,
            theme: theme,
            handStyle: backend,
            clockFace: 'quarterTicks',
          ),
        );
        final all = await _raster(
          tester,
          ClockPainter(
            time: _time,
            theme: theme,
            handStyle: backend,
            clockFace: 'allTicks',
          ),
        );
        final radius = 128 * (backend == 'image' ? .765 : .885);
        for (var minute = 0; minute < 60; minute++) {
          final angle = minute * 2 * math.pi / 60 - math.pi / 2;
          final x = (128 + radius * math.cos(angle)).round();
          final y = (128 + radius * math.sin(angle)).round();
          var changed = false;
          for (var dy = -1; dy <= 1; dy++) {
            for (var dx = -1; dx <= 1; dx++) {
              final offset = ((y + dy) * 256 + x + dx) * 4;
              for (var channel = 0; channel < 4; channel++) {
                if (quarter[offset + channel] != all[offset + channel]) {
                  changed = true;
                }
              }
            }
          }
          expect(
            changed,
            minute % 15 != 0,
            reason: '$backend minute mark $minute',
          );
        }
        final outer = 128 * (backend == 'image' ? .78 : .90);
        expect(
          _markArea(all, 0, outer),
          greaterThan(_markArea(all, 5, outer)),
          reason: 'Quarter marks are larger than hour marks',
        );
        expect(
          _markArea(all, 5, outer),
          greaterThan(_markArea(all, 6, outer)),
          reason: 'Hour marks are larger than minute marks',
        );
      },
    );
    testWidgets(
      '$backend unframed presets suppress decorative face and frame art',
      (tester) async {
        final solidImage = await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          Canvas(recorder).drawRect(
            const Rect.fromLTWH(0, 0, 256, 256),
            Paint()..color = Colors.blue,
          );
          return recorder.endRecording().toImage(256, 256);
        });
        addTearDown(solidImage!.dispose);
        final theme = ClockTheme.defaultForSkin(AppSkin.helio, false);
        for (final style in [
          ClockFaceStyle.handsOnly,
          ClockFaceStyle.quarterTicks,
          ClockFaceStyle.allTicks,
        ]) {
          final plain = ClockPainter(
            time: _time,
            theme: theme,
            handStyle: backend,
            clockFace: style.name,
          );
          final decorated = ClockPainter(
            time: _time,
            theme: theme,
            handStyle: backend,
            clockFace: style.name,
            bezelReplacesBorder: true,
            bezelImage: solidImage,
            overlayImage: solidImage,
            clockFaceImage: solidImage,
            backgroundPainter: _SolidPainter(),
          );
          expect(
            await _raster(tester, decorated),
            orderedEquals(await _raster(tester, plain)),
            reason: style.name,
          );
        }
        if (backend == 'image') {
          final plain = await _raster(
            tester,
            ClockPainter(
              time: _time,
              theme: theme,
              handStyle: backend,
              clockFace: 'frameAndHands',
            ),
          );
          for (final overlay in [false, true]) {
            final decorated = await _raster(
              tester,
              ClockPainter(
                time: _time,
                theme: theme,
                handStyle: backend,
                clockFace: 'frameAndHands',
                bezelReplacesBorder: true,
                bezelImage: overlay ? null : solidImage,
                overlayImage: overlay ? solidImage : null,
              ),
            );
            expect(
              _changedPixels(plain, decorated),
              greaterThan(1000),
              reason:
                  'An unmarked frame retains its '
                  '${overlay ? 'overlay' : 'original bezel'} artwork',
            );
          }
        }
        final frameAtAnotherTime = await _raster(
          tester,
          ClockPainter(
            time: _time.add(const Duration(hours: 5, minutes: 23)),
            theme: theme,
            handStyle: backend,
            clockFace: 'frameOnly',
          ),
        );
        expect(
          frameAtAnotherTime,
          isNot(
            orderedEquals(
              await _raster(
                tester,
                ClockPainter(
                  time: _time,
                  theme: theme,
                  handStyle: backend,
                  clockFace: 'frameOnly',
                ),
              ),
            ),
          ),
        );
      },
    );

    testWidgets('$backend ticks by default and smooth remains opt-in', (
      tester,
    ) async {
      final theme = ClockTheme.defaultForSkin(AppSkin.helio, false);
      ClockPainter painter(int millis, {bool smooth = false}) => ClockPainter(
        time: _time.add(Duration(milliseconds: millis)),
        theme: theme,
        handStyle: backend,
        smoothSeconds: smooth,
        clockFace: 'handsOnly',
      );
      expect(ClockPainter(time: _time, theme: theme).smoothSeconds, isFalse);
      expect(AnalogClock(time: _time).smoothSeconds, isFalse);
      expect(
        await _raster(tester, painter(0)),
        orderedEquals(await _raster(tester, painter(900))),
      );
      expect(
        await _raster(tester, painter(0, smooth: true)),
        isNot(orderedEquals(await _raster(tester, painter(900, smooth: true)))),
      );
      expect(
        await _raster(tester, painter(0)),
        isNot(orderedEquals(await _raster(tester, painter(1000)))),
      );
    });
  }

  for (final skin in [
    AppSkin.classic,
    AppSkin.minimal,
    AppSkin.helio,
    AppSkin.natureRetreat,
    AppSkin.metropolis,
    AppSkin.cyberpunk,
  ]) {
    testWidgets('${skin.id} advertised variants differ with its real artwork', (
      tester,
    ) async {
      final config = ThemeService.getSkinConfiguration(skin);
      expect(
        config.defaultClockFace,
        skin == AppSkin.classic
            ? 'allHours'
            : skin == AppSkin.cyberpunk
            ? 'framedAllTicks'
            : 'framedQuarterTicks',
      );
      final supported = config.availableClockFaces;
      expect(supported, contains(config.defaultClockFace));
      expect(supported.toSet().length, supported.length);
      for (final id in supported) {
        expect(
          ClockFaceStyle.parse(id)?.name,
          id,
          reason: 'Only canonical supported presets are advertised',
        );
      }
      final components = config.components;
      Future<ui.Image?> image(String? path) =>
          path == null ? Future.value() : loadImage(path);
      final loaded = await tester.runAsync(
        () => Future.wait([
          image(components?.bezelImage),
          image(components?.hourHandImage),
          image(components?.minuteHandImage),
          image(components?.secondHandImage),
          image(components?.centerHubImage),
          image(components?.tickImage),
          image(components?.overlayImage),
        ]),
      );
      for (var i = 0; i < loaded!.length; i++) {
        if (loaded[i] != null) addTearDown(loaded[i]!.dispose);
      }
      final declared = [
        components?.bezelImage,
        components?.hourHandImage,
        components?.minuteHandImage,
        components?.secondHandImage,
        components?.centerHubImage,
        components?.tickImage,
        components?.overlayImage,
      ];
      for (var i = 0; i < declared.length; i++) {
        if (declared[i] != null) {
          expect(
            loaded[i],
            isNotNull,
            reason: 'Declared artwork ${declared[i]} must decode',
          );
        }
      }
      for (final brightness in Brightness.values) {
        ClockPainter painter(
          String face,
          DateTime time, {
          bool withoutBezel = false,
        }) => ClockPainter(
          time: time,
          theme: ThemeService.getClockTheme(skin, brightness),
          clockFace: face,
          handStyle: config.effects?.handStyle ?? 'standard',
          displayFontFamily: config.typography.displayFontFamily,
          bezelImage: withoutBezel ? null : loaded[0],
          markingsRadius: components?.markingsRadius,
          hourHandImage: loaded[1],
          minuteHandImage: loaded[2],
          secondHandImage: loaded[3],
          centerHubImage: loaded[4],
          tickImage: loaded[5],
          overlayImage: loaded[6],
          bezelReplacesBorder: components?.bezelImage != null,
          faceMaskTransparent: components?.faceIsTransparent ?? false,
          hourHandRotationOffsetDegrees:
              components?.resolvedHourHandRotationOffsetDegrees ?? 0,
          minuteHandRotationOffsetDegrees:
              components?.resolvedMinuteHandRotationOffsetDegrees ?? 0,
          secondHandRotationOffsetDegrees:
              components?.resolvedSecondHandRotationOffsetDegrees ?? 0,
        );
        final rasters = <String>{};
        final rastersByFace = <String, Uint8List>{};
        for (final face in supported) {
          final bytes = await _raster(tester, painter(face, _time));
          rastersByFace[face] = bytes;
          expect(
            rasters.add(base64Encode(bytes)),
            isTrue,
            reason: '${skin.id} $brightness $face',
          );
          expect(
            bytes[(128 * 256 + 128) * 4 + 3],
            greaterThan(0),
            reason: '$face hub',
          );
          final ticking = await _raster(
            tester,
            painter(face, _time.add(const Duration(seconds: 1))),
          );
          expect(
            _changedPixels(bytes, ticking, central: true),
            greaterThan(0),
            reason:
                '${skin.id} $brightness $face ticks with its real decoded hands',
          );
          final style = ClockFaceStyle.parse(face)!;
          if (components != null && !style.showsFrame) {
            expect(
              bytes,
              orderedEquals(
                await _raster(tester, painter(face, _time, withoutBezel: true)),
              ),
              reason: '$face suppresses frame artwork',
            );
          }
        }
        if (config.effects?.handStyle == 'image') {
          final emptyFrame = rastersByFace['frameAndHands']!;
          const bezelInnerRadius = 128 * .82;
          const outerInnerRadius = 128 * .94;
          const outerOuterRadius = 128 * .99;
          expect(
            _opaqueInAnnulus(
              emptyFrame,
              innerRadius: bezelInnerRadius,
              outerRadius: outerInnerRadius,
            ),
            greaterThan(100),
            reason:
                '${skin.id} $brightness samples opaque production bezel art',
          );
          for (final face in [
            'framedQuarterTicks',
            'framedAllTicks',
            'quarterNumbers',
            'allHours',
          ]) {
            // Art padding varies by skin: test the visible bezel body as well
            // as its outer contour, safely beyond all numerals and ticks.
            for (final (inner, outer) in [
              (bezelInnerRadius, outerInnerRadius),
              (outerInnerRadius, outerOuterRadius),
            ]) {
              expect(
                _changedPixelsInAnnulus(
                  emptyFrame,
                  rastersByFace[face]!,
                  innerRadius: inner,
                  outerRadius: outer,
                ),
                0,
                reason:
                    '${skin.id} $brightness $face retains the identical '
                    'outer bezel pixels of frameAndHands at $inner–$outer',
              );
            }
          }
          expect(
            _changedPixelsInAnnulus(
              emptyFrame,
              await _raster(
                tester,
                painter('frameAndHands', _time, withoutBezel: true),
              ),
              innerRadius: bezelInnerRadius,
              outerRadius: outerInnerRadius,
            ),
            greaterThan(100),
            reason: '${skin.id} $brightness retains its real bezel artwork',
          );

          final markingsRadius = components!.markingsRadius! * 128;
          expect(
            components.markingsRadius,
            skin == AppSkin.cyberpunk ? .59 : .78,
          );
          final framedQuarter = rastersByFace['framedQuarterTicks']!;
          final framedAll = rastersByFace['framedAllTicks']!;
          for (final marked in [framedQuarter, framedAll]) {
            // The rounded stroke and antialiasing extend up to three pixels
            // beyond the configured outer endpoint of each production tick.
            expect(
              _changedPixelsInAnnulus(
                emptyFrame,
                marked,
                innerRadius: markingsRadius + 3,
                outerRadius: 128,
              ),
              0,
              reason:
                  '${skin.id} $brightness functional ticks stay inside '
                  'the configured markings radius and its stroke edge',
            );
            expect(
              _changedPixelsInAnnulus(
                emptyFrame,
                marked,
                innerRadius: 0,
                outerRadius: markingsRadius + 3,
              ),
              greaterThan(20),
              reason:
                  '${skin.id} $brightness adds functional ticks '
                  'inside the original frame',
            );
          }
          expect(
            _changedPixelsInAnnulus(
              framedQuarter,
              framedAll,
              innerRadius: 0,
              outerRadius: markingsRadius + 3,
            ),
            greaterThan(150),
            reason:
                '${skin.id} $brightness 4 vs 60 functional ticks '
                'remain distinct inside the same bezel',
          );
        }
        final quarter = await _raster(tester, painter('quarterTicks', _time));
        final all = await _raster(tester, painter('allTicks', _time));
        expect(
          _changedPixels(quarter, all),
          greaterThan(150),
          reason: '${skin.id} $brightness 4 vs 60 must visibly differ',
        );
      }
    });
  }

  test('a fixed clock repaints when its skin colors change', () {
    final old = ClockPainter(
      time: _time,
      theme: ClockTheme.defaultForSkin(AppSkin.helio, false),
    );
    final dark = ClockPainter(
      time: _time,
      theme: ClockTheme.defaultForSkin(AppSkin.helio, true),
    );
    expect(dark.shouldRepaint(old), isTrue);
  });
}

final _time = DateTime.utc(2026, 10, 23, 3, 17, 41);

Future<Uint8List> _raster(WidgetTester tester, ClockPainter painter) async {
  return (await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), const Size(256, 256));
    final picture = recorder.endRecording();
    final image = await picture.toImage(256, 256);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final result = Uint8List.fromList(bytes!.buffer.asUint8List());
    image.dispose();
    picture.dispose();
    return result;
  }))!;
}

int _changedPixels(Uint8List a, Uint8List b, {bool central = false}) {
  var count = 0;
  for (var y = 0; y < 256; y++) {
    for (var x = 0; x < 256; x++) {
      if (central && (x - 128) * (x - 128) + (y - 128) * (y - 128) > 80 * 80)
        continue;
      final offset = (y * 256 + x) * 4;
      for (var channel = 0; channel < 4; channel++) {
        if (a[offset + channel] != b[offset + channel]) {
          count++;
          break;
        }
      }
    }
  }
  return count;
}

int _opaqueInOuterRing(Uint8List bytes) {
  var count = 0;
  for (var y = 0; y < 256; y++) {
    for (var x = 0; x < 256; x++) {
      final squared = (x - 128) * (x - 128) + (y - 128) * (y - 128);
      if (squared >= 119 * 119 &&
          squared <= 127 * 127 &&
          bytes[(y * 256 + x) * 4 + 3] > 100)
        count++;
    }
  }
  return count;
}

int _opaqueInAnnulus(
  Uint8List bytes, {
  required double innerRadius,
  required double outerRadius,
}) {
  var count = 0;
  for (var y = 0; y < 256; y++) {
    for (var x = 0; x < 256; x++) {
      final squared = (x - 128) * (x - 128) + (y - 128) * (y - 128);
      if (squared >= innerRadius * innerRadius &&
          squared <= outerRadius * outerRadius &&
          bytes[(y * 256 + x) * 4 + 3] > 200) {
        count++;
      }
    }
  }
  return count;
}

int _changedPixelsInAnnulus(
  Uint8List a,
  Uint8List b, {
  required double innerRadius,
  required double outerRadius,
}) {
  var count = 0;
  for (var y = 0; y < 256; y++) {
    for (var x = 0; x < 256; x++) {
      final squared = (x - 128) * (x - 128) + (y - 128) * (y - 128);
      if (squared < innerRadius * innerRadius ||
          squared > outerRadius * outerRadius) {
        continue;
      }
      final offset = (y * 256 + x) * 4;
      for (var channel = 0; channel < 4; channel++) {
        if (a[offset + channel] != b[offset + channel]) {
          count++;
          break;
        }
      }
    }
  }
  return count;
}

int _markArea(Uint8List bytes, int minute, double outer) {
  final angle = minute * 2 * math.pi / 60 - math.pi / 2;
  final direction = Offset(math.cos(angle), math.sin(angle));
  var count = 0;
  for (var y = 0; y < 256; y++) {
    for (var x = 0; x < 256; x++) {
      final delta = Offset(x - 128, y - 128);
      final radial = delta.dx * direction.dx + delta.dy * direction.dy;
      final tangent = delta.dx * direction.dy - delta.dy * direction.dx;
      if (radial >= outer - 15 &&
          radial <= outer + 2 &&
          tangent.abs() <= 3 &&
          bytes[(y * 256 + x) * 4 + 3] > 100)
        count++;
    }
  }
  return count;
}

class _SolidPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint()..color = Colors.red);
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
