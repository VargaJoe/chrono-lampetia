// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/main.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/atmosphere.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/application/clock_controller.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/skin_preview_page.dart';
import 'package:solar_time/src/features/solar_day/presentation/today_page.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  final skins = <String, AppSkin>{};
  final time = DateTime(2026, 10, 28, 12);
  final preferences = DisplayPreferences.defaults().copyWith(
    componentVisibility: {
      for (final component in ClockComponent.values) component: false,
    },
  );

  setUpAll(() async {
    temporary = await Directory.systemTemp.createTemp('solar-background-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => temporary.path,
        );
    // Real imports exercise validation and revision-scoped asset loading.
    final root = Directory('examples/community_skin/copper_dunes');
    for (final variant in ['static', 'empty', 'atmosphere']) {
      final archive = Archive();
      final id = 'community.background_$variant';
      for (final file in root.listSync(recursive: true).whereType<File>()) {
        final name = file.path
            .substring(root.path.length + 1)
            .replaceAll('\\', '/');
        var content = file.readAsBytesSync();
        if (name == 'skin.json' || name == 'manifest.json') {
          final json = jsonDecode(utf8.decode(content)) as Map<String, dynamic>;
          json['id'] = id;
          if (name == 'skin.json') {
            json.remove('components');
            json.remove('effects');
            json['backgroundImage'] = 'assets/night.png';
            json.remove('atmosphere');
            if (variant != 'static') {
              json['atmosphere'] = {
                if (variant == 'atmosphere')
                  for (final key in ['dawn', 'noon', 'dusk', 'night'])
                    key: 'assets/noon.png',
              };
            }
          }
          content = Uint8List.fromList(utf8.encode(jsonEncode(json)));
        }
        archive.addFile(ArchiveFile(name, content.length, content));
      }
      final imported = await SkinPackageService.instance.importBytes(
        Uint8List.fromList(ZipEncoder().encode(archive)!),
      );
      skins[variant] = imported.skin;
    }
    await ThemeService.loadJsonSkins();
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    await temporary.delete(recursive: true);
  });

  for (final variant in ['static', 'empty', 'atmosphere']) {
    testWidgets('$variant backdrop is shared by home, preview and Today', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final store = ClockSessionStore();
      await store.save(
        ClockSession(
          source: LocationSourceType.manual,
          fixedTimeMode: true,
          fixedDateTime: time,
        ),
      );
      final clock = ClockController(store: store, automaticTimers: false);
      await clock.initialize();
      addTearDown(clock.dispose);
      final skin = skins[variant]!;
      final config = ThemeService.getSkinConfiguration(skin);
      final expectedPath =
          variant == 'atmosphere'
              ? config.atmosphere!['noon']!
              : config.backgroundImage!;
      final data = await SkinAssets.load(expectedPath);
      final expectedBytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final pages = <Widget>[
        MyHomePage(
          title: 'Test',
          currentThemeMode: ThemeMode.light,
          setThemeMode: (_) {},
          selectedSkin: skin,
          setSelectedSkin: (_) {},
          displayPreferences: preferences,
          onDisplayPreferencesChanged: (_) {},
          clockController: clock,
        ),
        SkinPreviewPage(initialSkin: skin, initialPreferences: preferences),
        TodayPage(clock: clock, skin: skin),
      ];
      for (final page in pages) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeService.getTheme(skin, Brightness.light),
            home: page,
          ),
        );
        await tester.pumpAndSettle();
        final images = tester.widgetList<Image>(
          find.descendant(
            of: find.byType(AtmosphereBackdrop),
            matching: find.byType(Image),
          ),
        );
        expect(images, isNotEmpty, reason: '$variant ${page.runtimeType}');
        for (final image in images) {
          expect(image.image, isA<MemoryImage>());
          expect((image.image as MemoryImage).bytes, expectedBytes);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  test('widget uses static art for absent or empty atmosphere', () async {
    final skin = skins['static']!;
    final config = ThemeService.getSkinConfiguration(skin);
    Future<Uint8List> render(
      Map<String, String>? atmosphere,
      String? background,
    ) => const WidgetBitmapRenderer().renderPng(
      logicalSize: const Size(140, 140),
      solarTime: time,
      offset: Duration.zero,
      clockTheme: ThemeService.getClockTheme(skin, Brightness.light),
      atmosphereStills: atmosphere,
      backgroundImagePath: background,
      bezelImagePath: null,
      showAtmosphere: true,
      transparentBackground: false,
      showDigital: false,
      showHands: false,
      skinId: skin.id,
      pixelRatio: 1,
    );
    final static = await render(null, config.backgroundImage);
    expect(await render({}, config.backgroundImage), static);
    expect(static, isNot(await render(null, null)));
    final atmosphere =
        ThemeService.getSkinConfiguration(skins['atmosphere']!).atmosphere;
    expect(
      await render(atmosphere, config.backgroundImage),
      await render(atmosphere, null),
      reason: 'Declared atmosphere stills take precedence over static artwork.',
    );
  });
}
