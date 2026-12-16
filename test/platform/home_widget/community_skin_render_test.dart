// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/atmosphere.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/platform/home_widget/solar_home_widget_service.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';

import '../../helpers/m2_test_harness.dart';

final _time = DateTime.utc(2026, 10, 26, 3, 17, 41);
const _prefix = 'solar-skin:community.render-test:revision-one/';
const _nextPrefix = 'solar-skin:community.render-test:revision-two/';
const _effects = SkinEffects(
  handStyle: 'image',
  glowMaxOpacity: 0,
  widgetTransparent: WidgetTransparentEffects(
    dualSilhouette: false,
    handOutline: false,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, Uint8List> assets;
  late ClockTheme theme;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.loadJsonSkins();
    theme = ThemeService.getClockTheme(AppSkin.classic, Brightness.light);
    assets = {
      '${_prefix}assets/face.png': await _png(Colors.pink),
      '${_prefix}assets/bezel.png': await _png(Colors.red, ring: true),
      '${_prefix}assets/hour.png': await _png(
        Colors.green,
        width: 6,
        height: 50,
      ),
      '${_prefix}assets/minute.png': await _png(
        Colors.blue,
        width: 4,
        height: 60,
      ),
      '${_prefix}assets/second.png': await _png(
        Colors.yellow,
        width: 2,
        height: 70,
      ),
      '${_prefix}assets/hub.png': await _png(Colors.cyan),
      '${_prefix}assets/tick.png': await _png(Colors.purple),
      '${_prefix}assets/overlay.png': await _png(Colors.orange, ring: true),
    };
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SkinAssets.replaceImported(assets);
  });

  tearDown(() => SkinAssets.replaceImported({}));

  test(
    'every imported preset paints the same component art as the app',
    () async {
      final images = await Future.wait(assets.keys.map(loadImage));
      expect(
        images,
        everyElement(isNotNull),
        reason: 'All external art must decode',
      );
      try {
        final variants = <String>{};
        for (final face in ClockFaceStyle.values) {
          final actual = await _render(theme, face: face.name);
          final expected = await _paint(
            ClockPainter(
              time: _time,
              theme: theme,
              clockFace: face.name,
              clockFaceImage: images[0],
              bezelImage: images[1],
              hourHandImage: images[2],
              minuteHandImage: images[3],
              secondHandImage: images[4],
              centerHubImage: images[5],
              tickImage: images[6],
              overlayImage: images[7],
              handStyle: 'image',
              markingsRadius: .72,
              bezelReplacesBorder: true,
              glowMaxOpacity: 0,
              showSecondsHand: false,
            ),
          );
          expect(await _rgba(actual), expected, reason: face.name);
          expect(variants.add(base64Encode(actual)), isTrue, reason: face.name);
        }
        final withoutArt = await _render(
          theme,
          components: const SkinComponents(),
        );
        expect(
          await _render(theme),
          isNot(withoutArt),
          reason:
              'A successfully imported package must use its component pixels',
        );
      } finally {
        for (final image in images) {
          image?.dispose();
        }
      }
    },
  );

  test(
    'digital community widgets keep the preset frame and omit hand art',
    () async {
      final handsOnly = await _render(theme, face: 'handsOnly', digital: true);
      final framed = await _render(theme, face: 'frameAndHands', digital: true);
      expect(handsOnly, isNot(framed));
      final changedHandArt =
          Map<String, Uint8List>.from(assets)
            ..['${_prefix}assets/hour.png'] = await _png(Colors.black)
            ..['${_prefix}assets/minute.png'] = await _png(Colors.black)
            ..['${_prefix}assets/second.png'] = await _png(Colors.black)
            ..['${_prefix}assets/hub.png'] = await _png(Colors.black);
      SkinAssets.replaceImported(changedHandArt);
      expect(
        await _render(theme, face: 'frameAndHands', digital: true),
        framed,
      );
    },
  );

  test(
    'minute-refreshed community widgets omit frozen second-hand art',
    () async {
      final original = await _render(theme);
      SkinAssets.replaceImported({
        ...assets,
        '${_prefix}assets/second.png': await _png(Colors.black),
      });
      expect(await _render(theme), original);
    },
  );

  test('community widget digital uses its registered display family', () async {
    final font = FontLoader('CommunityRenderTestDisplay')
      ..addFont(rootBundle.load('assets/fonts/Fraunces-VF.ttf'));
    await font.load();
    final defaultFont = await _render(theme, digital: true);
    final importedFont = await _render(
      theme,
      digital: true,
      displayFontFamily: 'CommunityRenderTestDisplay',
    );
    expect(importedFont, isNot(defaultFont));
  });

  test(
    'community without effects keeps the app default instrument hands',
    () async {
      Future<Uint8List> render({SkinEffects? effects}) =>
          const WidgetBitmapRenderer().renderPng(
            logicalSize: const Size(140, 140),
            solarTime: _time,
            offset: Duration.zero,
            clockTheme: theme,
            atmosphereStills: null,
            bezelImagePath: null,
            showAtmosphere: false,
            transparentBackground: true,
            showDigital: false,
            skinId: 'community.no-effects',
            clockFace: 'allHours',
            effects: effects,
            pixelRatio: 1,
          );
      final defaultPixels = await _rgba(await render());
      expect(
        defaultPixels,
        await _rgba(
          await render(effects: const SkinEffects(handStyle: 'instrument')),
        ),
        reason:
            'Omitting optional effects must retain the app default hand artwork.',
      );
      expect(
        defaultPixels,
        isNot(
          await _rgba(
            await render(effects: const SkinEffects(handStyle: 'standard')),
          ),
        ),
        reason:
            'An explicit standard style must still select its distinct hand artwork.',
      );
    },
  );

  test(
    'widget face selection reads current and legacy settings with support rules',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'displaySettings.v1',
        jsonEncode({
          'displayPreferences': {'selectedClockFace': 'ALL_TICKS'},
        }),
      );
      expect(
        SolarHomeWidgetService.resolveClockFace(prefs, AppSkin.minimal),
        ClockFaceStyle.allTicks,
      );
      await prefs.setString(
        'displaySettings.v1',
        jsonEncode({
          'displayPreferences': {'selectedClockFace': 'branded'},
        }),
      );
      expect(
        SolarHomeWidgetService.resolveClockFace(prefs, AppSkin.minimal),
        ClockFaceStyle.framedQuarterTicks,
      );
      await prefs.remove('displaySettings.v1');
      await prefs.setString(
        'displayPreferences',
        jsonEncode({'selectedClockFace': 'Quarter Hours'}),
      );
      expect(
        SolarHomeWidgetService.resolveClockFace(prefs, AppSkin.classic),
        ClockFaceStyle.quarterNumbers,
      );
      final classicDefault =
          ClockFaceStyle.parse(
            ThemeService.getSkinConfiguration(AppSkin.classic).defaultClockFace,
          )!;
      await prefs.setString(
        'displaySettings.v1',
        jsonEncode({
          'displayPreferences': {
            'selectedClockFace': 'unsupported-retired-decoration',
          },
        }),
      );
      expect(
        SolarHomeWidgetService.resolveClockFace(prefs, AppSkin.classic),
        classicDefault,
      );
      await prefs.setString('displaySettings.v1', '{damaged');
      expect(
        SolarHomeWidgetService.resolveClockFace(prefs, AppSkin.classic),
        classicDefault,
      );
    },
  );

  testWidgets('reimport replaces decoded art and disposes old images', (
    tester,
  ) async {
    await tester.pumpWidget(_clock(theme, _prefix));
    await waitForM2ClockAssets(tester);
    final first = _painter(tester);
    final firstImages = [
      first.clockFaceImage!,
      first.bezelImage!,
      first.hourHandImage!,
    ];

    SkinAssets.replaceImported({
      for (final entry in assets.entries)
        entry.key.replaceFirst(_prefix, _nextPrefix): entry.value,
    });
    await tester.pumpWidget(_clock(theme, _nextPrefix));
    await waitForM2ClockAssets(tester);
    final second = _painter(tester);
    expect(second.clockFaceImage, isNot(same(first.clockFaceImage)));
    expect(firstImages.every((image) => image.debugDisposed), isTrue);
    final secondImages = [
      second.clockFaceImage!,
      second.bezelImage!,
      second.hourHandImage!,
    ];
    await tester.pumpWidget(const SizedBox.shrink());
    expect(secondImages.every((image) => image.debugDisposed), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'slow earlier loads cannot replace a new face or update after disposal',
    (tester) async {
      final slow = Completer<ByteData?>();
      final disposed = Completer<ByteData?>();
      final data = ByteData.sublistView(assets.values.first);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'slow-face.png') return slow.future;
        if (path == 'disposed-face.png') return disposed.future;
        return data;
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      Widget clock(String path) => MaterialApp(
        home: AnalogClock(
          time: _time,
          clockTheme: theme,
          running: false,
          clockFaceImage: path,
        ),
      );
      await tester.pumpWidget(clock('slow-face.png'));
      await tester.pumpWidget(clock('${_prefix}assets/face.png'));
      await waitForM2ClockAssets(tester);
      final current = _painter(tester).clockFaceImage;
      slow.complete(data);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(_painter(tester).clockFaceImage, same(current));

      await tester.pumpWidget(clock('disposed-face.png'));
      await tester.pumpWidget(const SizedBox.shrink());
      disposed.complete(data);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'atmosphere resolves imported image bytes and missing-key fallback',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AtmosphereBackdrop(
            stills: const {'noon': '${_prefix}assets/face.png'},
            solarHour: 12,
            isDark: false,
          ),
        ),
      );
      expect(find.byType(Image), findsWidgets);
      expect(
        tester
            .widgetList<Image>(find.byType(Image))
            .every((image) => image.image is MemoryImage),
        isTrue,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: AtmosphereBackdrop(
            stills: {'noon': 'solar-skin:missing/assets/noon.png'},
            solarHour: 12,
            isDark: false,
          ),
        ),
      );
      // Missing imported revisions fall back without asking the asset bundle
      // to look up a key that only the private package store can resolve.
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).gradient != null,
        ),
        findsWidgets,
      );
      expect(find.byType(RawImage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

SkinComponents _components(String prefix) => SkinComponents(
  bezelImage: '${prefix}assets/bezel.png',
  hourHandImage: '${prefix}assets/hour.png',
  minuteHandImage: '${prefix}assets/minute.png',
  secondHandImage: '${prefix}assets/second.png',
  centerHubImage: '${prefix}assets/hub.png',
  tickImage: '${prefix}assets/tick.png',
  overlayImage: '${prefix}assets/overlay.png',
  markingsRadius: .72,
);

Widget _clock(ClockTheme theme, String prefix) => MaterialApp(
  home: AnalogClock(
    time: _time,
    running: false,
    clockTheme: theme,
    clockFaceImage: '${prefix}assets/face.png',
    components: _components(prefix),
    handStyle: 'image',
  ),
);

ClockPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(AnalogClock),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as ClockPainter;

Future<Uint8List> _render(
  ClockTheme theme, {
  String face = 'framedQuarterTicks',
  SkinComponents? components,
  bool digital = false,
  String? displayFontFamily,
}) => const WidgetBitmapRenderer().renderPng(
  logicalSize: const Size(140, 140),
  solarTime: _time,
  offset: Duration.zero,
  clockTheme: theme,
  atmosphereStills: null,
  bezelImagePath: null,
  showAtmosphere: false,
  transparentBackground: true,
  showDigital: digital,
  digitalInBezel: digital,
  showHands: !digital,
  skinId: 'community.render-test',
  effects: _effects,
  components: components ?? _components(_prefix),
  clockFace: face,
  clockFaceImagePath: '${_prefix}assets/face.png',
  displayFontFamily: displayFontFamily,
  pixelRatio: 1,
);

Future<Uint8List> _png(
  Color color, {
  int width = 24,
  int height = 24,
  bool ring = false,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (ring) {
    canvas.drawCircle(
      Offset(width / 2, height / 2),
      width / 2 - 2,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  } else {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = color,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

Future<Uint8List> _paint(ClockPainter painter) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), const Size(140, 140));
  final picture = recorder.endRecording();
  final image = await picture.toImage(140, 140);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

Future<Uint8List> _rgba(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  codec.dispose();
  final bytes = await frame.image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  frame.image.dispose();
  return bytes!.buffer.asUint8List();
}
