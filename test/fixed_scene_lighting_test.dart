// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/atmosphere.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/fixed_scene_lighting.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';

const _source = 'solar-skin:fixed-scene-test/master.png';
const _stills = {
  'dawn': _source,
  'noon': _source,
  'dusk': _source,
  'night': _source,
};
const _theme = ClockTheme(
  analogClockFace: Colors.transparent,
  analogClockBorder: Colors.transparent,
  analogClockBorderWidth: 0,
  analogHourHand: Colors.white,
  analogMinuteHand: Colors.white,
  analogSecondHand: Colors.white,
  analogClockNumbers: Colors.white,
  analogClockTicks: Colors.white,
  digitalBackground: Colors.transparent,
  digitalForeground: Colors.white,
  digitalBorder: Colors.transparent,
  solarTimeBackground: Colors.transparent,
  solarTimeForeground: Colors.white,
  solarTimeAccent: Colors.white,
);

Future<Uint8List> _rgba(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  codec.dispose();
  return bytes!.buffer.asUint8List();
}

Future<Uint8List> _widget(
  FixedSceneEffects? scene,
  double hour,
  Size size,
) async => _rgba(
  await const WidgetBitmapRenderer().renderPng(
    logicalSize: size,
    pixelRatio: 1,
    solarTime: DateTime.utc(
      2026,
      11,
      6,
      hour.floor(),
      ((hour % 1) * 60).round(),
    ),
    offset: Duration.zero,
    clockTheme: _theme,
    atmosphereStills: _stills,
    bezelImagePath: null,
    showAtmosphere: true,
    transparentBackground: false,
    showDigital: false,
    showHands: false,
    clockFace: 'handsOnly',
    effects: scene == null ? null : SkinEffects(fixedScene: scene),
  ),
);

Future<Uint8List> _app(
  WidgetTester tester,
  FixedSceneEffects? scene,
  double hour,
  Size size,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('scene'),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: AtmosphereBackdrop(
          key: UniqueKey(),
          stills: _stills,
          solarHour: hour,
          isDark: false,
          fixedScene: scene,
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    await precacheImage(
      SkinAssets.imageProvider(_source),
      tester.element(find.byType(AtmosphereBackdrop)),
    );
  });
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('scene')),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }))!;
}

void _samePixels(Uint8List a, Uint8List b) {
  expect(a.length, b.length);
  var maximum = 0;
  for (var i = 0; i < a.length; i++) {
    final delta = (a[i] - b[i]).abs();
    if (delta > maximum) maximum = delta;
  }
  expect(maximum, lessThanOrEqualTo(1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List source;
  setUpAll(() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 100, 200),
      Paint()..color = const Color(0xFF788878),
    );
    canvas.drawRect(
      const Rect.fromLTWH(48, 0, 4, 200),
      Paint()..color = const Color(0xFFC05040),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 98, 100, 4),
      Paint()..color = const Color(0xFF4050C0),
    );
    // Unlit daylight glass reflects cool sky, with neutral cross-mullions.
    canvas.drawRect(
      const Rect.fromLTWH(60, 100, 8, 8),
      Paint()..color = const Color(0xFF486EAA),
    );
    canvas.drawRect(
      const Rect.fromLTWH(65, 105, 3, 3),
      Paint()..color = const Color(0xFF485B64),
    );
    canvas.drawRect(
      const Rect.fromLTWH(63, 100, 2, 8),
      Paint()..color = const Color(0xFF707070),
    );
    canvas.drawRect(
      const Rect.fromLTWH(60, 103, 8, 2),
      Paint()..color = const Color(0xFF707070),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(100, 200);
    source =
        (await image.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List();
    image.dispose();
    picture.dispose();
  });
  setUp(() => SkinAssets.replaceImported({_source: source}));
  tearDown(() {
    SkinAssets.replaceImported({});
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  for (final profile in ['woodland', 'city']) {
    for (final size in [const Size(100, 200), const Size(320, 100)]) {
      testWidgets(
        '$profile fixed master app/widget pixels and four lighting states at $size',
        (tester) async {
          final effects = FixedSceneEffects(
            profile: profile,
            lights: const [
              FixedSceneLight(
                x: .6,
                y: .5,
                width: .02,
                height: .02,
                color: Color(0xFFFFC080),
              ),
            ],
          );
          final states = <String>{};
          for (final hour in [0.0, 6.0, 12.0, 18.5, 9.0]) {
            final app = await _app(tester, effects, hour, size);
            final widget =
                (await tester.runAsync(() => _widget(effects, hour, size)))!;
            _samePixels(app, widget);
            final painters =
                tester
                    .widgetList<CustomPaint>(find.byType(CustomPaint))
                    .map((paint) => paint.painter)
                    .whereType<FixedScenePainter>();
            expect(
              painters,
              hasLength(1),
              reason: 'One master bitmap, not layered geometry.',
            );
            expect(painters.single.image.width, 100);
            expect(painters.single.image.height, 200);
            if (hour != 9) states.add(sha256.convert(app).toString());
            expect(tester.takeException(), isNull);
          }
          expect(states, hasLength(4));
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets(
    'noon is the untouched master and optional null preserves legacy scene',
    (tester) async {
      final original = await _app(tester, null, 12, const Size(320, 100));
      for (final profile in ['woodland', 'city']) {
        final fixed = await _app(
          tester,
          FixedSceneEffects(profile: profile),
          12,
          const Size(320, 100),
        );
        _samePixels(original, fixed);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'wide cover crop anchors lights to source rectangles and clips offscreen emissions',
    (tester) async {
      final geometry = FixedSceneGeometry(
        const Size(100, 200),
        const Size(400, 100),
      );
      expect(geometry.source, const Rect.fromLTWH(0, 87.5, 100, 25));
      const light = FixedSceneLight(
        x: .6,
        y: .5,
        width: .08,
        height: .04,
        color: Color(0xFFFFC080),
      );
      expect(geometry.lightRect(light), const Rect.fromLTWH(240, 50, 32, 32));
      const out = FixedSceneLight(
        x: .6,
        y: .1,
        width: .02,
        height: .02,
        color: Colors.white,
      );
      final baseline =
          (await tester.runAsync(
            () => _widget(
              const FixedSceneEffects(profile: 'city'),
              0,
              const Size(400, 100),
            ),
          ))!;
      final lit =
          (await tester.runAsync(
            () => _widget(
              const FixedSceneEffects(profile: 'city', lights: [light]),
              0,
              const Size(400, 100),
            ),
          ))!;
      final cropped =
          (await tester.runAsync(
            () => _widget(
              const FixedSceneEffects(profile: 'city', lights: [out]),
              0,
              const Size(400, 100),
            ),
          ))!;
      final center = (58 * 400 + 244) * 4;
      expect(lit[center], greaterThan(baseline[center] + 40));
      expect(lit[center + 1], greaterThan(baseline[center + 1] + 20));
      for (final point in [const Offset(256, 58), const Offset(244, 66)]) {
        final mullion = (point.dy.toInt() * 400 + point.dx.toInt()) * 4;
        for (var channel = 0; channel < 4; channel++) {
          expect(
            (lit[mullion + channel] - baseline[mullion + channel]).abs(),
            lessThanOrEqualTo(1),
            reason: 'Source mullions must not become a flat lamp.',
          );
        }
      }
      final dimmerPane = (78 * 400 + 266) * 4;
      expect(
        lit[center],
        greaterThan(lit[dimmerPane] + 20),
        reason: 'Existing source pane intensity detail survives emission.',
      );
      _samePixels(baseline, cropped);
    },
  );

  testWidgets('woodland fireflies still emit over cool source pixels', (
    tester,
  ) async {
    const size = Size(400, 100);
    final baseline =
        (await tester.runAsync(
          () => _widget(const FixedSceneEffects(profile: 'woodland'), 0, size),
        ))!;
    final lit =
        (await tester.runAsync(
          () => _widget(
            const FixedSceneEffects(
              profile: 'woodland',
              lights: [
                FixedSceneLight(
                  x: .8,
                  y: .5,
                  width: .01,
                  height: .01,
                  color: Color(0xFFFFC080),
                ),
              ],
            ),
            0,
            size,
          ),
        ))!;
    final firefly = (52 * 400 + 322) * 4;
    expect(lit[firefly], greaterThan(baseline[firefly] + 80));
  });

  test('city lamps stay off throughout daylight and switch on after dusk', () {
    double power(double hour) {
      final scene = AtmosphereMath.blend(hour);
      return FixedSceneLighting.blend(
        'city',
        scene.fromKey,
        scene.toKey,
        scene.t,
      ).lightIntensity;
    }

    for (final hour in [6.0, 9.0, 10 + 10 / 60, 12.0, 15.0, 17.9, 18.0]) {
      expect(
        power(hour),
        closeTo(0, 1e-12),
        reason: 'Daylight lamps must be off at $hour.',
      );
    }
    expect(power(18.5), greaterThan(0));
    expect(power(19.5), closeTo(.95, .001));
    expect(power(22.0), closeTo(.95, .001));
    expect(power(0.0), closeTo(.95, .001));
    expect(power(5.5), inExclusiveRange(0, .95));
  });

  test(
    'bundled parser rejects malformed lighting and geometry-changing masters',
    () {
      expect(SkinEffects.fromJson({}).fixedScene, isNull);
      expect(
        () => FixedSceneEffects.fromJson({'profile': 'random'}),
        throwsFormatException,
      );
      expect(
        () => FixedSceneEffects.fromJson({'profile': 'city', 'lights': null}),
        throwsFormatException,
      );
      expect(
        () => FixedSceneLight.fromJson({
          'x': .99,
          'y': 0,
          'width': .02,
          'height': .02,
          'color': '#FFC080',
        }),
        throwsFormatException,
      );
      expect(
        () => const FixedSceneEffects(
          profile: 'city',
        ).masterPath({..._stills, 'night': 'other.png'}),
        throwsFormatException,
      );
    },
  );
}
