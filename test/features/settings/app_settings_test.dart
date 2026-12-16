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
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/settings/application/app_settings.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;

  setUpAll(() async {
    temporary = await Directory.systemTemp.createTemp(
      'solar-startup-settings-',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => temporary.path,
        );
    final archive = Archive();
    final root = Directory('examples/community_skin/copper_dunes');
    for (final file in root.listSync(recursive: true).whereType<File>()) {
      final path = file.path
          .substring(root.path.length + 1)
          .replaceAll('\\', '/');
      final bytes = file.readAsBytesSync();
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }
    await SkinPackageService.instance.importBytes(
      Uint8List.fromList(ZipEncoder().encode(archive)!),
    );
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

  test('concurrent theme requests share one in-flight load', () async {
    final first = ThemeService.loadJsonSkins();
    expect(identical(first, ThemeService.loadJsonSkins()), isTrue);
    await first;
  });

  test(
    'legacy settings and damaged canonical settings still migrate',
    () async {
      SharedPreferences.setMockInitialValues({
        AppSettings.preferencesKey: '{broken',
        'themeMode': ThemeMode.dark.index,
        'selectedSkin': 'cyberpunk',
        'displayPreferences': jsonEncode(
          DisplayPreferences.defaults()
              .copyWith(readabilityPanels: true)
              .toJson(),
        ),
      });
      final settings = await AppSettings.load();
      expect(settings.themeMode, ThemeMode.dark);
      expect(settings.skin.id, 'cyberpunk');
      expect(settings.display.readabilityPanels, isTrue);
    },
  );

  test(
    'unavailable skin and damaged values use safe startup defaults',
    () async {
      SharedPreferences.setMockInitialValues({
        AppSettings.preferencesKey: jsonEncode({
          'themeMode': 100,
          'selectedSkin': 'community.unavailable',
          'displayPreferences': 'broken',
        }),
      });
      final settings = await AppSettings.load();
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.skin, ThemeService.defaultSkin);
      expect(settings.display.toJson(), DisplayPreferences.defaults().toJson());
    },
  );

  testWidgets(
    'first home frame uses the saved community skin and display mode',
    (tester) async {
      final display = DisplayPreferences.defaults().copyWith(
        readabilityPanels: true,
      );
      SharedPreferences.setMockInitialValues({
        AppSettings.preferencesKey: jsonEncode({
          'themeMode': ThemeMode.dark.index,
          'selectedSkin': 'community.copper_dunes',
          'displayPreferences': display.toJson(),
        }),
      });
      final settings = await tester.runAsync(AppSettings.load);
      await tester.pumpWidget(MyApp(initialSettings: settings!));
      final home = tester.widget<MyHomePage>(find.byType(MyHomePage));
      expect(home.selectedSkin.id, 'community.copper_dunes');
      expect(home.currentThemeMode, ThemeMode.dark);
      expect(home.displayPreferences.readabilityPanels, isTrue);
      // Check the very first build, before an asynchronous preferences update
      // could have hidden the old default-skin flash.
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
