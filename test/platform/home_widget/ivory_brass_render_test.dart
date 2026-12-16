// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

import '../../helpers/m2_test_harness.dart';
import '../../helpers/m2_home_fixture.dart';
import '../../skin_package_service_test.dart' as fixtures;

const _source = 'examples/community_skin/ivory_brass';
const _export = bool.fromEnvironment('EXPORT_IVORY_BRASS');
final _time = DateTime.utc(2026, 11, 7, 10, 10);

Uint8List _package() {
  Map<String, dynamic> json(String name) =>
      jsonDecode(File('$_source/$name').readAsStringSync())
          as Map<String, dynamic>;
  return fixtures.packageBytes(
    skin: json('skin.json'),
    manifest: json('manifest.json'),
    extra: {
      for (final name in ['README.txt', 'LICENSE.txt'])
        name: File('$_source/$name').readAsBytesSync(),
    },
  );
}

ClockTheme _theme(SkinConfiguration config, Brightness mode) =>
    (mode == Brightness.light
            ? config.clockTheme!.light
            : config.clockTheme!.dark)
        .toClockTheme();

SkinEffects _effects(
  SkinConfiguration config, {
  String? numeral,
  String? hand,
}) => SkinEffects(
  handStyle: hand ?? config.effects!.handStyle,
  numeralStyle: numeral ?? config.effects!.numeralStyle,
  solidBackground: config.effects!.solidBackground,
  outlinedReadouts: config.effects!.outlinedReadouts,
  offsetBadge: config.effects!.offsetBadge,
  glowMaxOpacity: config.effects!.glowMaxOpacity,
  widgetTransparent: config.effects!.widgetTransparent,
);

Future<Uint8List> _render(
  SkinConfiguration config,
  Brightness mode, {
  String face = 'allHours',
  bool clear = false,
  bool atmosphere = true,
  bool digital = false,
  bool beside = false,
  WidgetDigital2x2Layout layout = WidgetDigital2x2Layout.inline,
  Size size = const Size(180, 180),
  Color? background,
  ClockTheme? scenery,
  SkinEffects? effects,
}) => const WidgetBitmapRenderer().renderPng(
  logicalSize: size,
  solarTime: _time,
  offset: const Duration(minutes: 34, seconds: 56),
  clockTheme: _theme(config, mode),
  sceneryClockTheme: scenery,
  backgroundColor: background ?? config.getColors(mode).background,
  atmosphereStills: null,
  bezelImagePath: null,
  showAtmosphere: atmosphere,
  transparentBackground: clear,
  showDigital: digital || beside,
  showHands: !digital,
  digitalInBezel: digital && !beside,
  digitalLayout: layout,
  clockFace: face,
  effects: effects ?? config.effects,
  components: config.components,
  displayFontFamily: config.typography.displayFontFamily,
  fontFamily: config.typography.fontFamily,
  displayFontWeight: 400,
  pixelRatio: 1,
);

Future<Uint8List> _rgba(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

Future<void> _save(String name, Uint8List bytes) async {
  if (!_export) return;
  final file = File('build/skin-review/ivory-brass/$name.png');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes);
}

Future<Uint8List> _paint(
  SkinConfiguration config,
  Brightness mode,
  String face,
) async {
  final recorder = ui.PictureRecorder();
  ClockPainter(
    time: _time,
    theme: _theme(config, mode),
    clockFace: face,
    handStyle: config.effects!.handStyle,
    numeralStyle: config.effects!.numeralStyle,
    markingsRadius: config.components!.markingsRadius,
    displayFontFamily: config.typography.displayFontFamily,
    glowMaxOpacity: 0,
    showSecondsHand: false,
  ).paint(Canvas(recorder), const Size(180, 180));
  final picture = recorder.endRecording();
  final image = await picture.toImage(180, 180);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late SkinConfiguration config;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    // Resolve and check the fixture target before any file mutation. A unique
    // child avoids deleting or replacing previous evidence and never uses the
    // owner's application-support directory.
    final workspace = Directory.current.resolveSymbolicLinksSync();
    final reviewRoot = Directory('$workspace/build/skin-review').absolute.path;
    final storeRoot =
        Directory('$reviewRoot/ivory-brass/fixture-store').absolute.path;
    final runRoot =
        Directory(
          '$storeRoot/run-${DateTime.now().microsecondsSinceEpoch}',
        ).absolute.path;
    String normalized(String path) => path.replaceAll('\\', '/').toLowerCase();
    expect(
      normalized(runRoot).startsWith('${normalized(reviewRoot)}/'),
      isTrue,
    );
    await Directory(runRoot).create(recursive: true);
    expect(
      normalized(Directory(runRoot).resolveSymbolicLinksSync()).startsWith(
        '${normalized(Directory(reviewRoot).resolveSymbolicLinksSync())}/',
      ),
      isTrue,
    );
    var supportDirectoryRequested = false;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async {
        if (call.method == 'getApplicationSupportDirectory') {
          supportDirectoryRequested = true;
          return runRoot;
        }
        throw MissingPluginException(
          'Unexpected path request in isolated skin fixture: ${call.method}',
        );
      },
    );
    await loadM2Fonts();
    final storage = fixtures.MemoryStorage();
    final writer = SkinPackageService(storage: storage);
    final installed = await writer.importBytes(_package());
    final restarted = SkinPackageService(storage: storage);
    await restarted.initialize();
    config = restarted.configurations[installed.id]!;
    expect(config.skin.id, 'community.ivory_brass');
    // Exercise the production resolver using the real built archive during an
    // evidence run. Ordinary tests remain runnable from the tracked sources.
    final nativeBytes =
        _export
            ? File(
              'artifacts/skin-review/ivory-brass-1.0.0.solar-skin',
            ).readAsBytesSync()
            : _package();
    final nativeInstalled = await SkinPackageService.instance.importBytes(
      nativeBytes,
    );
    expect(supportDirectoryRequested, isTrue);
    await ThemeService.loadJsonSkins();
    expect(
      ThemeService.getSkinConfiguration(nativeInstalled.skin).skin.id,
      'community.ivory_brass',
    );
    if (_export) {
      await File(
        '$reviewRoot/ivory-brass/fixture-store-location.txt',
      ).writeAsString('$runRoot\n');
    }
  });
  tearDownAll(() {
    SkinAssets.replaceImported({});
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
  });

  for (final mode in Brightness.values) {
    testWidgets(
      'real imported ClockHomeView uses the ${mode.name} palette and Roman eyelet clock',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await pumpM2Home(
          tester,
          skin: config.skin,
          brightness: mode,
          solarTime: _time,
          localTime: DateTime(2026, 11, 7, 9, 35, 4),
          locationTitle: 'Budapest – public reference',
          preferences: m2Preferences(readabilityPanels: false, showMap: false),
        );
        expect(
          tester.widget<ClockHomeView>(find.byType(ClockHomeView)).skin.id,
          'community.ivory_brass',
        );
        final analog = tester.widget<AnalogClock>(find.byType(AnalogClock));
        expect(analog.handStyle, 'eyelet');
        expect(analog.numeralStyle, 'roman');
        expect(find.text('10:10:00'), findsOneWidget);
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('m2-capture')),
          );
          final image = await boundary.toImage(pixelRatio: 2);
          final rgba = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          final background = config.getColors(mode).background;
          expect(rgba!.buffer.asUint8List().sublist(0, 4), [
            (background.r * 255).round(),
            (background.g * 255).round(),
            (background.b * 255).round(),
            255,
          ]);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          await _save('home-${mode.name}', png!.buffer.asUint8List());
        });
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  test(
    'all eight imported faces match the real shared app painter in both palettes',
    () async {
      for (final mode in Brightness.values) {
        final variants = <String>{};
        for (final face in config.availableClockFaces) {
          final png = await _render(
            config,
            mode,
            face: face,
            background: Colors.transparent,
          );
          expect(
            await _rgba(png),
            await _paint(config, mode, face),
            reason: '${mode.name} $face',
          );
          expect(
            variants.add(base64Encode(png)),
            isTrue,
            reason: '$face must retain its own marks/frame policy',
          );
          await _save(
            'face-${mode.name}-$face',
            await _render(config, mode, face: face),
          );
        }
      }
    },
  );

  test(
    'Roman labels reach numbered widget presets without altering unnumbered faces',
    () async {
      for (final face in ['allHours', 'quarterNumbers']) {
        expect(
          await _render(config, Brightness.light, face: face),
          isNot(
            await _render(
              config,
              Brightness.light,
              face: face,
              effects: _effects(config, numeral: 'arabic'),
            ),
          ),
        );
      }
      expect(
        await _render(config, Brightness.light, face: 'handsOnly'),
        await _render(
          config,
          Brightness.light,
          face: 'handsOnly',
          effects: _effects(config, numeral: 'arabic'),
        ),
      );
    },
  );

  test(
    'real solid palette, clear/background-off policy and launcher modes render after import',
    () async {
      for (final mode in Brightness.values) {
        for (final clear in [false, true]) {
          for (final variant in ['analog', 'stacked', 'inline', 'wide']) {
            final wide = variant == 'wide';
            final digital = variant == 'stacked' || variant == 'inline';
            final png = await _render(
              config,
              mode,
              clear: clear,
              digital: digital,
              beside: wide,
              size: wide ? const Size(320, 140) : const Size(180, 180),
              layout:
                  variant == 'stacked'
                      ? WidgetDigital2x2Layout.stacked
                      : WidgetDigital2x2Layout.inline,
            );
            final rgba = await _rgba(png);
            if (clear) {
              expect(rgba[3], 0);
            } else {
              final expected = config.getColors(mode).background;
              expect(rgba.sublist(0, 4), [
                (expected.r * 255).round(),
                (expected.g * 255).round(),
                (expected.b * 255).round(),
                255,
              ]);
            }
            await _save(
              'widget-${mode.name}-${clear ? 'clear' : 'solid'}-$variant',
              png,
            );
          }
        }
        expect(
          await _render(config, mode, clear: true),
          await _render(config, mode, atmosphere: false),
          reason: 'Atmosphere-off remains a clear launcher choice',
        );
      }
    },
  );

  test('clear dual-silhouette launcher keeps the eyelet center open', () async {
    const side = 320.0;
    final eyelet = await _rgba(
      await _render(
        config,
        Brightness.dark,
        clear: true,
        face: 'handsOnly',
        size: const Size(side, side),
      ),
    );
    final plain = await _rgba(
      await _render(
        config,
        Brightness.dark,
        clear: true,
        face: 'handsOnly',
        size: const Size(side, side),
        effects: _effects(config, hand: 'lancet'),
      ),
    );
    final hourAngle = (10 + 10 / 60) * math.pi / 6 - math.pi / 2;
    final distance = side / 2 * .48 * .72;
    final x = (side / 2 + math.cos(hourAngle) * distance).round();
    final y = (side / 2 + math.sin(hourAngle) * distance).round();
    final alpha = (y * side.toInt() + x) * 4 + 3;
    expect(
      eyelet[alpha],
      lessThan(64),
      reason: 'The hand opening must remain transparent through its silhouette',
    );
    expect(
      plain[alpha],
      greaterThan(200),
      reason: 'The same point is solid blue steel on a lancet hand',
    );
  });
  test(
    'solid light digital ink ignores a conflicting nighttime scenery palette',
    () async {
      final expected = await _render(config, Brightness.light, digital: true);
      final conflicting = await _render(
        config,
        Brightness.light,
        digital: true,
        scenery: _theme(config, Brightness.dark),
      );
      expect(
        conflicting,
        expected,
        reason:
            'Solid ivory backgrounds must retain their configured dark ink at every solar hour',
      );
    },
  );
  testWidgets(
    'real imported solid home retains light ink at night with declared atmosphere stops',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      final fixtureSkin =
          (await tester.runAsync(() async {
            final recorder = ui.PictureRecorder();
            Canvas(recorder).drawColor(const Color(0xFFFF00FF), BlendMode.src);
            final picture = recorder.endRecording();
            final image = await picture.toImage(1, 1);
            picture.dispose();
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            final skin =
                jsonDecode(File('$_source/skin.json').readAsStringSync())
                    as Map<String, dynamic>;
            final manifest =
                jsonDecode(File('$_source/manifest.json').readAsStringSync())
                    as Map<String, dynamic>;
            for (final document in [skin, manifest]) {
              document['id'] = 'community.ivory_brass_solid_atmosphere_fixture';
              document['name'] = 'Ivory & Brass atmosphere fixture';
            }
            skin['atmosphere'] = {
              for (final stop in ['dawn', 'noon', 'dusk', 'night'])
                stop: 'assets/fixture.png',
            };
            final installed = await SkinPackageService.instance.importBytes(
              fixtures.packageBytes(
                skin: skin,
                manifest: manifest,
                extra: {'assets/fixture.png': png!.buffer.asUint8List()},
              ),
            );
            await ThemeService.loadJsonSkins();
            return installed.skin;
          }))!;
      final actual = ThemeService.getSkinConfiguration(fixtureSkin);
      expect(actual.effects!.solidBackground, isTrue);
      expect(actual.effects!.outlinedReadouts, isFalse);
      expect(actual.atmosphere, hasLength(4));
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('solid-atmosphere-regression'),
          child: MaterialApp(
            theme: ThemeService.getTheme(fixtureSkin, Brightness.light),
            home: ClockHomeView(
              skin: fixtureSkin,
              preferences: m2Preferences(
                readabilityPanels: false,
                showMap: false,
              ),
              solarTime: DateTime.utc(2026, 11, 7, 22),
              localTime: DateTime(2026, 11, 7, 21, 25),
              locationTitle: 'Budapest – public reference',
              sourceLabel: 'PUBLIC FIXTURE',
              dropdownItems: const [
                DropdownMenuItem(
                  value: 'budapest',
                  child: Text('Budapest – public reference'),
                ),
              ],
              dropdownValue: 'budapest',
              onLocationChanged: (_) {},
              onSettings: () {},
              onLocationSettings: () {},
              onRefresh: () {},
              running: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final time = tester.widget<Text>(find.text('22:00:00'));
      expect(
        time.style!.color,
        _theme(actual, Brightness.light).digitalForeground,
        reason:
            'Retained atmosphere metadata must not select pale dark-mode ink on the solid ivory background',
      );
      await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('solid-atmosphere-regression')),
        );
        final image = await boundary.toImage();
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        final color = actual.getColors(Brightness.light).background;
        expect(bytes!.buffer.asUint8List().sublist(0, 4), [
          (color.r * 255).round(),
          (color.g * 255).round(),
          (color.b * 255).round(),
          255,
        ]);
      });
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
