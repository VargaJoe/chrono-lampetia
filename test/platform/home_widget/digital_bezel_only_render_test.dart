// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

import '../../helpers/m2_test_harness.dart';

const _prefix = 'solar-skin:community.digital-regression:fixture/assets/';
const _decoration = SkinComponents(
  bezelImage: '${_prefix}bezel.png',
  overlayImage: '${_prefix}overlay.png',
  markingsRadius: .8,
);
const _imageComponents = SkinComponents(
  bezelImage: '${_prefix}bezel.png',
  overlayImage: '${_prefix}overlay.png',
  hourHandImage: '${_prefix}hour.png',
  minuteHandImage: '${_prefix}minute.png',
  secondHandImage: '${_prefix}second.png',
  centerHubImage: '${_prefix}hub.png',
  tickImage: '${_prefix}tick.png',
  markingsRadius: .8,
);
const _framed = [
  'frameAndHands',
  'framedQuarterTicks',
  'framedAllTicks',
  'quarterNumbers',
  'allHours',
  'branded',
];
const _unframed = ['handsOnly', 'quarterTicks', 'allTicks'];
final _time = DateTime.utc(2026, 11, 16, 10, 10);

ClockTheme _theme({
  Color markings = Colors.green,
  Color hands = Colors.purple,
}) => ClockTheme(
  analogClockFace: const Color(0xFF202536),
  analogClockBorder: Colors.blue,
  analogClockBorderWidth: 2,
  analogHourHand: hands,
  analogMinuteHand: hands,
  analogSecondHand: hands,
  analogClockNumbers: markings,
  analogClockTicks: markings,
  digitalBackground: const Color(0xFF101524),
  digitalForeground: Colors.white,
  digitalBorder: Colors.blue,
  solarTimeBackground: Colors.transparent,
  solarTimeForeground: Colors.white,
  solarTimeAccent: Colors.white,
);

Future<Uint8List> _asset(
  Color color, {
  bool ring = false,
  double radius = 46,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (ring) {
    canvas.drawCircle(
      const Offset(50, 50),
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  } else {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 100, 100),
      Paint()..color = color,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(100, 100);
  picture.dispose();
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

Future<Uint8List> _render({
  String hand = 'instrument',
  String face = 'allHours',
  bool clear = false,
  bool digital = true,
  bool wide = false,
  bool showHands = true,
  WidgetDigital2x2Layout layout = WidgetDigital2x2Layout.stacked,
  SkinComponents? components,
  String? clockFaceImagePath,
  ClockTheme? theme,
  DateTime? time,
}) => const WidgetBitmapRenderer().renderPng(
  logicalSize: wide ? const Size(320, 140) : const Size(160, 160),
  solarTime: time ?? _time,
  offset: Duration.zero,
  clockTheme: theme ?? _theme(),
  backgroundColor: const Color(0xFF101524),
  atmosphereStills: null,
  bezelImagePath: null,
  showAtmosphere: true,
  transparentBackground: clear,
  showDigital: digital || wide,
  showHands: showHands,
  digitalInBezel: digital && !wide,
  digitalLayout: layout,
  clockFace: face,
  clockFaceImagePath: clockFaceImagePath,
  effects: SkinEffects(
    handStyle: hand,
    numeralStyle: 'roman',
    solidBackground: true,
    outlinedReadouts: false,
    glowMaxOpacity: 0,
    widgetTransparent: const WidgetTransparentEffects(
      digitalFill: Colors.white,
      captionFill: Colors.white,
      dualSilhouette: true,
      handOutline: true,
    ),
  ),
  components: components ?? (hand == 'image' ? _imageComponents : _decoration),
  displayFontFamily: 'Figtree',
  fontFamily: 'Figtree',
  pixelRatio: 1,
);

Future<Uint8List> _paint(ClockPainter painter) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), const Size(160, 160));
  final picture = recorder.endRecording();
  final image = await picture.toImage(160, 160);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, Uint8List> assets;
  setUpAll(() async {
    await loadM2Fonts();
    assets = {
      '${_prefix}bezel.png': await _asset(Colors.red, ring: true),
      '${_prefix}overlay.png': await _asset(
        Colors.orange,
        ring: true,
        radius: 40,
      ),
      '${_prefix}hour.png': await _asset(Colors.yellow),
      '${_prefix}minute.png': await _asset(Colors.cyan),
      '${_prefix}second.png': await _asset(Colors.pink),
      '${_prefix}hub.png': await _asset(Colors.purple),
      '${_prefix}tick.png': await _asset(Colors.green),
      '${_prefix}dial.png': await _asset(Colors.lime),
    };
  });
  setUp(() => SkinAssets.replaceImported(assets));
  tearDown(() => SkinAssets.replaceImported({}));

  for (final layout in WidgetDigital2x2Layout.values) {
    test(
      'digital $layout omits functional preset marks in every painter path and background mode',
      () async {
        for (final hand in ['standard', 'instrument', 'eyelet', 'image']) {
          for (final clear in [false, true]) {
            final framed = await _render(
              hand: hand,
              face: 'frameAndHands',
              clear: clear,
              layout: layout,
            );
            for (final face in _framed) {
              expect(
                await _render(
                  hand: hand,
                  face: face,
                  clear: clear,
                  layout: layout,
                ),
                framed,
                reason:
                    '$hand $face clear=$clear: frame art remains, ticks/numerals/brand do not',
              );
            }
            final plain = await _render(
              hand: hand,
              face: 'handsOnly',
              clear: clear,
              layout: layout,
            );
            for (final face in _unframed) {
              expect(
                await _render(
                  hand: hand,
                  face: face,
                  clear: clear,
                  layout: layout,
                ),
                plain,
                reason:
                    '$hand $face clear=$clear: an unframed digital clock has no functional marks',
              );
            }
            expect(
              framed,
              isNot(plain),
              reason:
                  'The selected decorative frame policy must remain visible',
            );
          }
        }
      },
    );
  }

  test(
    'digital ignores functional images/colors and forces hands/hub off even with the API default',
    () async {
      final changedAssets = {
        ...assets,
        for (final part in ['hour', 'minute', 'second', 'hub', 'tick'])
          '$_prefix$part.png': await _asset(Colors.black),
      };
      for (final layout in WidgetDigital2x2Layout.values) {
        for (final clear in [false, true]) {
          SkinAssets.replaceImported(assets);
          final original = await _render(
            hand: 'image',
            clear: clear,
            layout: layout,
          );
          expect(
            await _render(
              hand: 'image',
              clear: clear,
              layout: layout,
              showHands: false,
            ),
            original,
          );
          SkinAssets.replaceImported(changedAssets);
          expect(
            await _render(
              hand: 'image',
              clear: clear,
              layout: layout,
              theme: _theme(markings: Colors.yellow, hands: Colors.black),
            ),
            original,
            reason:
                'Neither functional PNGs nor procedural numeral/tick colors may affect a digital-only clock',
          );
        }
      }
    },
  );

  test(
    'digital retains original bezel/overlay artwork and dynamic stacked/inline time',
    () async {
      for (final layout in WidgetDigital2x2Layout.values) {
        final decorated = await _render(hand: 'image', layout: layout);
        final bare = await _render(
          hand: 'image',
          layout: layout,
          components: const SkinComponents(),
        );
        expect(
          decorated,
          isNot(bare),
          reason: 'The real decorative PNGs must still decode and paint',
        );
        expect(
          decorated,
          isNot(
            await _render(
              hand: 'image',
              layout: layout,
              time: DateTime.utc(2026, 11, 16, 3, 47),
            ),
          ),
          reason:
              'HH:mm stays live when functional analog elements are suppressed',
        );
      }
    },
  );

  test(
    'digital excludes baked analog face bitmaps while analog widgets retain them',
    () async {
      for (final layout in WidgetDigital2x2Layout.values) {
        for (final clear in [false, true]) {
          final withoutDial = await _render(
            hand: 'image',
            layout: layout,
            clear: clear,
          );
          expect(
            await _render(
              hand: 'image',
              layout: layout,
              clear: clear,
              clockFaceImagePath: '${_prefix}dial.png',
            ),
            withoutDial,
            reason:
                'A baked analog dial must never reintroduce indices behind digital HH:mm',
          );
        }
      }
      for (final wide in [false, true]) {
        expect(
          await _render(
            hand: 'image',
            digital: false,
            wide: wide,
            clockFaceImagePath: '${_prefix}dial.png',
          ),
          isNot(await _render(hand: 'image', digital: false, wide: wide)),
          reason: 'Analog 2x2/4x2 still use their configured face image',
        );
      }
    },
  );

  test(
    'analog 2x2 and wide 4x2 retain functional ticks/numerals for native and component skins',
    () async {
      for (final hand in ['standard', 'instrument', 'eyelet', 'image']) {
        for (final wide in [false, true]) {
          for (final clear in [false, true]) {
            final marked = await _render(
              hand: hand,
              digital: false,
              wide: wide,
              clear: clear,
            );
            expect(
              marked,
              isNot(
                await _render(
                  hand: hand,
                  digital: false,
                  wide: wide,
                  clear: clear,
                  face: 'frameAndHands',
                ),
              ),
              reason:
                  '$hand wide=$wide clear=$clear must keep analog dial information',
            );
          }
        }
      }
    },
  );

  test(
    'shared painter keeps old marking defaults and repaints when marking visibility changes',
    () async {
      final theme = _theme();
      ClockPainter painter({bool? marks}) =>
          marks == null
              ? ClockPainter(
                time: _time,
                theme: theme,
                clockFace: 'allHours',
                handStyle: 'instrument',
                showHands: false,
                glowMaxOpacity: 0,
              )
              : ClockPainter(
                time: _time,
                theme: theme,
                clockFace: 'allHours',
                handStyle: 'instrument',
                showHands: false,
                glowMaxOpacity: 0,
                showMarkings: marks,
              );
      final original = painter();
      expect(await _paint(original), await _paint(painter(marks: true)));
      expect(
        await _paint(original),
        isNot(await _paint(painter(marks: false))),
      );
      expect(painter(marks: true).shouldRepaint(original), isFalse);
      expect(painter(marks: false).shouldRepaint(original), isTrue);
    },
  );
}
