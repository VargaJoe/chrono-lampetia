// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// Opt-in evidence; real bundled fonts/assets, no owner preferences or map network.
// flutter test --no-pub tool/capture_skin_review_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/main.dart' show LocationSourceType, SavedLocation;
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/atmosphere.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/application/clock_controller.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/clock_readability.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/general_settings_page.dart';
import 'package:solar_time/src/features/settings/presentation/skin_preview_page.dart';
import 'package:solar_time/src/features/solar_day/presentation/today_page.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';
import '../test/helpers/m2_home_fixture.dart';
import '../test/helpers/m2_test_harness.dart';

const _label = String.fromEnvironment('REVIEW_LABEL', defaultValue: 'baseline');
final _output = Directory('build/skin-review/$_label');
const _reviewSkinId = String.fromEnvironment(
  'REVIEW_SKIN',
  defaultValue: 'helio',
);
AppSkin get _reviewSkin => switch (_reviewSkinId) {
  'nature_retreat' => AppSkin.natureRetreat,
  'metropolis' => AppSkin.metropolis,
  'cyberpunk' => AppSkin.cyberpunk,
  'classic' => AppSkin.classic,
  _ => AppSkin.helio,
};

Future<void> _sheet(
  String name,
  List<String> files,
  int columns,
  double cellWidth,
  double cellHeight,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xFF1A2435), BlendMode.src);
  final images = <ui.Image>[];
  for (final (i, file) in files.indexed) {
    final codec = await ui.instantiateImageCodec(
      await File('${_output.path}/$file.png').readAsBytes(),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    images.add(image);
    final origin = Offset(
      (i % columns) * cellWidth,
      (i ~/ columns) * cellHeight,
    );
    final label = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: file.replaceFirst('${_reviewSkin.id}_', ''),
        style: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 12,
          color: Colors.white,
        ),
      ),
    )..layout(maxWidth: cellWidth - 8);
    label.paint(canvas, origin + const Offset(4, 4));
    label.dispose();
    paintImage(
      canvas: canvas,
      rect: Rect.fromLTWH(
        origin.dx + 4,
        origin.dy + 24,
        cellWidth - 8,
        cellHeight - 28,
      ),
      image: image,
      fit: BoxFit.contain,
    );
  }
  final picture = recorder.endRecording();
  final output = await picture.toImage(
    (columns * cellWidth).round(),
    ((files.length / columns).ceil() * cellHeight).round(),
  );
  picture.dispose();
  await File('${_output.path}/$name.png').writeAsBytes(
    (await output.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List(),
  );
  output.dispose();
  for (final image in images) {
    image.dispose();
  }
}

Future<void> _capture(WidgetTester tester, String name, Finder finder) async {
  expect(tester.takeException(), isNull, reason: name);
  final boundary = tester.renderObject<RenderRepaintBoundary>(finder);
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '${_output.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    _output.createSync(recursive: true);
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
  });
  setUp(() {
    // This opt-in exporter is a Flutter test, outside the default test/ folder.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
  });
  for (final (scene, brightness, hour, minute) in [
    ('day', Brightness.light, 10, 10),
    ('dusk', Brightness.dark, 18, 30),
  ]) {
    testWidgets('Nature Retreat baseline $scene', (tester) async {
      await pumpM2Home(
        tester,
        skin: AppSkin.natureRetreat,
        brightness: brightness,
        solarTime: DateTime.utc(2026, 6, 21, hour, minute),
        localTime: DateTime(2026, 6, 21, hour, minute),
        fixedTime: false,
        preferences: m2Preferences(
          showMap: false,
          readabilityPanels: false,
        ).copyWith(
          selectedClockFace:
              ThemeService.getSkinConfiguration(_reviewSkin).defaultClockFace,
        ),
      );
      await _capture(
        tester,
        'nature_current_$scene',
        find.byKey(const ValueKey('m2-capture')),
      );
    });
  }
  const scenes = {'dawn': 6.0, 'noon': 12.0, 'dusk': 18.5, 'night': 0.0};
  for (final brightness in Brightness.values) {
    for (final scene in scenes.entries) {
      testWidgets('${_reviewSkin.name} ${brightness.name} ${scene.key}', (
        tester,
      ) async {
        final time = DateTime.utc(
          2026,
          6,
          21,
          scene.value.floor(),
          ((scene.value % 1) * 60).round(),
        );
        await pumpM2Home(
          tester,
          skin: _reviewSkin,
          brightness: brightness,
          solarTime: time,
          preferences: m2Preferences(readabilityPanels: false),
        );
        await _capture(
          tester,
          '${_reviewSkin.id}_${brightness.name}_${scene.key}',
          find.byKey(const ValueKey('m2-capture')),
        );
      });
    }
  }
  for (final variant in [
    'digital',
    'panels',
    'landscape',
    'desktop',
    'large_text',
  ]) {
    testWidgets('${_reviewSkin.name} $variant', (tester) async {
      final defaults = m2Preferences();
      await pumpM2Home(
        tester,
        skin: _reviewSkin,
        size: switch (variant) {
          'landscape' => const Size(640, 360),
          'desktop' => const Size(1280, 800),
          _ => const Size(320, 568),
        },
        textScale: variant == 'large_text' ? 2 : 1,
        preferences: defaults.copyWith(
          readabilityPanels: variant == 'panels',
          componentVisibility: {
            ...defaults.componentVisibility,
            ClockComponent.analogClock: variant != 'digital',
          },
        ),
      );
      await _capture(
        tester,
        '${_reviewSkin.id}_$variant',
        find.byKey(const ValueKey('m2-capture')),
      );
    });
  }
  testWidgets('${_reviewSkin.name} preview and Today', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    final theme = ThemeService.getTheme(_reviewSkin, Brightness.light);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page-capture'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: SkinPreviewPage(
            initialSkin: _reviewSkin,
            initialBrightness: Brightness.light,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await waitForM2ClockAssets(tester);
    await _capture(
      tester,
      '${_reviewSkin.id}_preview',
      find.byKey(const ValueKey('page-capture')),
    );
    final store = ClockSessionStore();
    await store.save(
      ClockSession(
        source: LocationSourceType.manual,
        manualLocation: const SavedLocation(
          name: 'Budapest – public reference',
          latitude: 47.4979,
          longitude: 19.0402,
        ),
        fixedTimeMode: true,
        fixedDateTime: DateTime(2026, 6, 21, 12),
      ),
    );
    final clock = ClockController(store: store, automaticTimers: false);
    await clock.initialize();
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page-capture'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: TodayPage(clock: clock, skin: _reviewSkin),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _capture(
      tester,
      '${_reviewSkin.id}_today',
      find.byKey(const ValueKey('page-capture')),
    );
    await tester.pumpWidget(const SizedBox());
    clock.dispose();
  });
  testWidgets('${_reviewSkin.name} widget variants', (tester) async {
    final config = ThemeService.getSkinConfiguration(_reviewSkin);
    await tester.runAsync(() async {
      for (final brightness in Brightness.values) {
        for (final scene in scenes.entries) {
          for (final mode in ['analog', 'stacked', 'inline', 'wide']) {
            for (final transparent in [
              false,
              if (brightness == Brightness.light) true,
            ]) {
              final time = DateTime.utc(
                2026,
                6,
                21,
                scene.value.floor(),
                ((scene.value % 1) * 60).round(),
              );
              final bytes = await const WidgetBitmapRenderer().renderPng(
                logicalSize:
                    mode == 'wide'
                        ? const Size(360, 180)
                        : const Size(180, 180),
                solarTime: time,
                offset: const Duration(minutes: 34, seconds: 56),
                clockTheme: ThemeService.getClockTheme(_reviewSkin, brightness),
                backgroundColor: config.getColors(brightness).background,
                sceneryClockTheme: ThemeService.getClockTheme(
                  _reviewSkin,
                  ClockReadability.sceneBrightness(scene.value, brightness),
                ),
                displayFontWeight:
                    config.effects?.outlinedReadouts == false
                        ? config.typography.headingWeight.value
                        : null,
                atmosphereStills: config.atmosphere,
                bezelImagePath: config.components?.bezelImage,
                showAtmosphere: true,
                transparentBackground: transparent,
                showDigital: mode != 'analog',
                showHands: mode == 'analog' || mode == 'wide',
                digitalInBezel: mode == 'stacked' || mode == 'inline',
                digitalLayout:
                    mode == 'inline'
                        ? WidgetDigital2x2Layout.inline
                        : WidgetDigital2x2Layout.stacked,
                skinId: _reviewSkin.id,
                effects: config.effects,
                components: config.components,
                clockFace: config.defaultClockFace,
                displayFontFamily: config.typography.displayFontFamily,
                fontFamily: config.typography.fontFamily,
                pixelRatio: 2,
              );
              await File(
                '${_output.path}/${_reviewSkin.id}_widget_${brightness == Brightness.dark ? 'dark_' : ''}${scene.key}_${mode}_${transparent ? 'clear' : 'scene'}.png',
              ).writeAsBytes(bytes);
            }
          }
        }
      }
    });
  });

  for (final brightness in Brightness.values) {
    testWidgets('accepted concept comparison ${brightness.name}', (
      tester,
    ) async {
      final hour = brightness == Brightness.light ? 10 : 22;
      await pumpM2Home(
        tester,
        skin: _reviewSkin,
        brightness: brightness,
        solarTime: DateTime.utc(2026, 6, 21, hour, 10),
        localTime: DateTime(2026, 6, 21, hour - 1, 35, 4),
        fixedTime: false,
        locationTitle: 'Budapest – public reference',
        preferences: m2Preferences(showMap: false, readabilityPanels: false),
      );
      await _capture(
        tester,
        '${_reviewSkin.id}_accepted_${brightness.name}',
        find.byKey(const ValueKey('m2-capture')),
      );
    });
  }

  testWidgets('${_reviewSkin.name} all faces and Settings evidence', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(960, 590);
    tester.view.devicePixelRatio = 1;
    final config = ThemeService.getSkinConfiguration(_reviewSkin);
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('faces'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeService.getTheme(_reviewSkin, brightness),
            home: Scaffold(
              body: GridView.count(
                crossAxisCount: 4,
                childAspectRatio: 240 / 290,
                children: [
                  for (final face in config.availableClockFaces.where(
                    (face) => face != 'branded',
                  ))
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnalogClock(
                          time: DateTime.utc(2026, 6, 21, 3, 17, 41),
                          running: false,
                          size: 215,
                          clockTheme: ThemeService.getClockTheme(
                            _reviewSkin,
                            brightness,
                          ),
                          clockFace: face,
                          handStyle: config.effects!.handStyle,
                          numeralStyle: config.effects!.numeralStyle,
                          components: config.components,
                          bezelReplacesBorder:
                              config.effects!.bezelReplacesBorder,
                          glowMaxOpacity: config.effects!.glowMaxOpacity,
                          displayFontFamily:
                              config.typography.displayFontFamily,
                        ),
                        const SizedBox(height: 10),
                        Text(ClockFaceStyle.parse(face)!.label),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await waitForM2ClockAssets(tester);
      await _capture(
        tester,
        '${_reviewSkin.id}_faces_${brightness.name}',
        find.byKey(const ValueKey('faces')),
      );
    }
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('settings'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeService.getTheme(_reviewSkin, Brightness.light),
          home: GeneralSettingsPage(
            isFixedTimeMode: true,
            currentThemeMode: ThemeMode.light,
            setThemeMode: (_) {},
            selectedSkin: _reviewSkin,
            setSelectedSkin: (_) {},
            simulationDateTime: DateTime(2026, 6, 21, 12),
            onFixedTimeModeChanged: (_) {},
            onSimulationDateTimeChanged: (_) {},
            displayPreferences: DisplayPreferences.defaults(),
            onDisplayPreferencesChanged: (_) {},
            onApplySettings: (_, __, ___, ____, _____) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final entry
        in {
          'visibility': 'DISPLAY SETTINGS',
          'faces': 'ANALOG CLOCK SETTINGS',
          'theme': 'Theme Mode:',
          'widget': 'ANDROID HOME SCREEN WIDGET',
          'fixed': 'TEST SETTINGS',
        }.entries) {
      await tester.ensureVisible(find.text(entry.value));
      await tester.pumpAndSettle();
      await _capture(
        tester,
        '${_reviewSkin.id}_settings_${entry.key}',
        find.byKey(const ValueKey('settings')),
      );
    }
  });

  testWidgets('active skin widget regression sheet', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawColor(const Color(0xFF1A2435), BlendMode.src);
      final images = <ui.Image>[];
      for (final (row, skin)
          in [
            AppSkin.helio,
            AppSkin.natureRetreat,
            AppSkin.metropolis,
            AppSkin.cyberpunk,
          ].indexed) {
        final config = ThemeService.getSkinConfiguration(skin);
        for (final (column, transparent) in [false, true].indexed) {
          final png = await const WidgetBitmapRenderer().renderPng(
            logicalSize: const Size(180, 180),
            solarTime: DateTime.utc(2026, 6, 21, 3, 17),
            offset: Duration.zero,
            clockTheme: ThemeService.getClockTheme(skin, Brightness.light),
            atmosphereStills: config.atmosphere,
            bezelImagePath: config.components?.bezelImage,
            showAtmosphere: true,
            transparentBackground: transparent,
            showDigital: false,
            skinId: skin.id,
            effects: config.effects,
            components: config.components,
            clockFace: 'allHours',
            displayFontFamily:
                config.typography.displayFontFamily ??
                config.typography.fontFamily,
            handStyle: config.effects?.handStyle,
            pixelRatio: 2,
          );
          final codec = await ui.instantiateImageCodec(png);
          final image = (await codec.getNextFrame()).image;
          codec.dispose();
          images.add(image);
          final rect = Rect.fromLTWH(
            column * 240 + 30,
            row * 230 + 30,
            180,
            180,
          );
          canvas.drawRect(rect, Paint()..color = const Color(0xFFDDD6C7));
          paintImage(canvas: canvas, rect: rect, image: image);
          final label = TextPainter(
            textDirection: TextDirection.ltr,
            text: TextSpan(
              text: '${skin.name} · ${transparent ? 'clear' : 'scene'}',
              style: const TextStyle(
                fontFamily: 'Figtree',
                fontSize: 14,
                color: Colors.white,
              ),
            ),
          )..layout();
          label.paint(canvas, Offset(column * 240 + 12, row * 230 + 6));
          label.dispose();
        }
      }
      final picture = recorder.endRecording();
      final sheet = await picture.toImage(480, 920);
      picture.dispose();
      await File('${_output.path}/widget_regression.png').writeAsBytes(
        (await sheet.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List(),
      );
      sheet.dispose();
      for (final image in images) {
        image.dispose();
      }
    });
  });

  testWidgets('${_reviewSkin.name} four fixed scene backgrounds', (
    tester,
  ) async {
    final config = ThemeService.getSkinConfiguration(_reviewSkin);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    for (final scene in scenes.entries) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('scene-capture'),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: AtmosphereBackdrop(
              stills: config.atmosphere ?? const {},
              fixedScene: config.effects?.fixedScene,
              solarHour: scene.value,
              isDark: false,
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        final context = tester.element(find.byType(AtmosphereBackdrop));
        for (final path
            in (config.atmosphere ?? <String, String>{}).values.toSet()) {
          await precacheImage(AssetImage(path), context);
        }
      });
      await tester.pumpAndSettle();
      await _capture(
        tester,
        '${_reviewSkin.id}_background_${scene.key}',
        find.byKey(const ValueKey('scene-capture')),
      );
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('comparison sheets', (tester) async {
    await tester.runAsync(() async {
      await _sheet(
        '${_reviewSkin.id}_four_stops',
        [
          for (final scene in scenes.keys)
            '${_reviewSkin.id}_background_$scene',
        ],
        4,
        244,
        556,
      );
      await _sheet(
        '${_reviewSkin.id}_four_home',
        [for (final scene in scenes.keys) '${_reviewSkin.id}_light_$scene'],
        4,
        244,
        556,
      );
      await _sheet(
        '${_reviewSkin.id}_accepted_pair',
        ['${_reviewSkin.id}_accepted_light', '${_reviewSkin.id}_accepted_dark'],
        2,
        390,
        872,
      );
      await _sheet(
        '${_reviewSkin.id}_scenes',
        [
          for (final mode in ['light', 'dark'])
            for (final scene in scenes.keys) '${_reviewSkin.id}_${mode}_$scene',
        ],
        4,
        242,
        535,
      );
      for (final background in ['scene', 'clear']) {
        await _sheet(
          '${_reviewSkin.id}_widgets_$background',
          [
            for (final scene in scenes.keys)
              for (final mode in ['analog', 'stacked', 'inline', 'wide'])
                '${_reviewSkin.id}_widget_${scene}_${mode}_$background',
          ],
          4,
          242,
          242,
        );
      }
      await _sheet(
        '${_reviewSkin.id}_widgets_dark',
        [
          for (final scene in scenes.keys)
            for (final mode in ['analog', 'stacked', 'inline', 'wide'])
              '${_reviewSkin.id}_widget_dark_${scene}_${mode}_scene',
        ],
        4,
        242,
        242,
      );
      await _sheet(
        '${_reviewSkin.id}_layouts',
        [
          for (final mode in [
            'digital',
            'panels',
            'large_text',
            'landscape',
            'desktop',
            'today',
            'preview',
          ])
            '${_reviewSkin.id}_$mode',
        ],
        3,
        320,
        460,
      );
      await _sheet(
        '${_reviewSkin.id}_settings',
        [
          for (final mode in [
            'visibility',
            'faces',
            'theme',
            'widget',
            'fixed',
          ])
            '${_reviewSkin.id}_settings_$mode',
        ],
        3,
        320,
        700,
      );
    });
  });
}
