// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/main.dart';
import 'package:solar_time/src/core/skin_packages/package_platform_native.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/settings/application/app_settings.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/general_settings_page.dart';

import '../../skin_package_service_test.dart' show packageBytes, skinJson;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'cold startup loads only the saved package before the first home',
    (tester) async {
      final root = Directory('build/skin-performance-20261116');
      root.createSync(recursive: true);
      final temporary = root.createTempSync('selected-startup-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      var storeAccesses = 0;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async {
        storeAccesses++;
        return temporary.path;
      });
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await temporary.delete(recursive: true);
      });
      late String unusedPath;
      late List<int> unusedBytes;
      await tester.runAsync(() async {
        final installer = SkinPackageService(
          storage: FileSkinPackageStorage(
            directoryPath: '${temporary.path}/skin_packages_v1',
          ),
        );
        await installer.importBytes(
          packageBytes(skin: skinJson(id: 'community.saved')),
        );
        final unused = await installer.importBytes(
          packageBytes(skin: skinJson(id: 'community.unused')),
        );
        // Unrelated disk damage must not enter the selected startup path.
        unusedPath =
            '${temporary.path}/skin_packages_v1/${unused.revision}.solar-skin';
        unusedBytes = await File(unusedPath).readAsBytes();
        await File(unusedPath).delete();
      });
      SharedPreferences.setMockInitialValues({'selectedSkin': 'metropolis'});
      final builtin = await tester.runAsync(AppSettings.load);
      expect(builtin!.skin.id, 'metropolis');
      expect(
        storeAccesses,
        0,
        reason: 'Built-in startup does not consult installed archives',
      );

      final saved = jsonEncode({
        'selectedSkin': 'community.saved',
        'themeMode': ThemeMode.dark.index,
        'displayPreferences':
            DisplayPreferences.defaults()
                .copyWith(readabilityPanels: true)
                .toJson(),
      });
      SharedPreferences.setMockInitialValues({
        AppSettings.preferencesKey: saved,
      });
      final selected = await tester.runAsync(AppSettings.load);
      expect(selected!.skin.id, 'community.saved');
      expect(
        SkinPackageService.instance.installed.single.id,
        'community.saved',
      );
      expect(ThemeService.skinById('community.unused'), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppSettings.preferencesKey), saved);
      await tester.pumpWidget(MyApp(initialSettings: selected));
      final home = tester.widget<MyHomePage>(find.byType(MyHomePage));
      expect(home.selectedSkin.id, 'community.saved');
      expect(home.currentThemeMode, ThemeMode.dark);
      expect(home.displayPreferences.readabilityPanels, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.runAsync(() => File(unusedPath).writeAsBytes(unusedBytes));
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: GeneralSettingsPage(
              isFixedTimeMode: false,
              currentThemeMode: selected.themeMode,
              setThemeMode: (_) {},
              selectedSkin: selected.skin,
              setSelectedSkin: (_) {},
              simulationDateTime: DateTime(2026, 11, 16, 12),
              onFixedTimeModeChanged: (_) {},
              onSimulationDateTimeChanged: (_) {},
              displayPreferences: selected.display,
              onDisplayPreferencesChanged: (_) {},
            ),
          ),
        );
        expect(find.text('Loading skins…'), findsOneWidget);
        await ThemeService.loadJsonSkins();
      });
      await tester.pumpAndSettle();
      expect(find.text('Loading skins…'), findsNothing);
      expect(ThemeService.skinById('community.unused'), isNotNull);
      expect(SkinPackageService.instance.installed, hasLength(2));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Settings preserves the selected skin after a store failure and retries on reopen',
    (tester) async {
      final root = Directory('build/skin-performance-20261116');
      root.createSync(recursive: true);
      final temporary = root.createTempSync('catalog-recovery-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      var failStoreRead = false;
      var failedStoreReads = 0;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async {
        if (failStoreRead) {
          failedStoreReads++;
          throw PlatformException(
            code: 'transient_community_store_unavailable',
          );
        }
        return temporary.path;
      });
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await temporary.delete(recursive: true);
      });

      final installer = SkinPackageService(
        storage: FileSkinPackageStorage(
          directoryPath: '${temporary.path}/skin_packages_v1',
        ),
      );
      await tester.runAsync(() async {
        for (final id in [
          'community.recovery_saved',
          'community.recovery_unused',
        ]) {
          await installer.importBytes(packageBytes(skin: skinJson(id: id)));
        }
      });
      final saved = jsonEncode({
        'selectedSkin': 'community.recovery_saved',
        'themeMode': ThemeMode.dark.index,
        'displayPreferences': DisplayPreferences.defaults().toJson(),
      });
      SharedPreferences.setMockInitialValues({
        AppSettings.preferencesKey: saved,
      });
      final selected = (await tester.runAsync(AppSettings.load))!;
      expect(selected.skin.id, 'community.recovery_saved');
      expect(ThemeService.isCatalogLoaded, isFalse);
      expect(ThemeService.skinById('community.recovery_unused'), isNull);

      Widget settings() => MaterialApp(
        home: GeneralSettingsPage(
          isFixedTimeMode: false,
          currentThemeMode: selected.themeMode,
          setThemeMode: (_) {},
          selectedSkin: selected.skin,
          setSelectedSkin: (_) {},
          simulationDateTime: DateTime(2026, 11, 19, 12),
          onFixedTimeModeChanged: (_) {},
          onSimulationDateTimeChanged: (_) {},
          displayPreferences: selected.display,
          onDisplayPreferencesChanged: (_) {},
        ),
      );

      failStoreRead = true;
      await tester.runAsync(() async {
        await tester.pumpWidget(settings());
        await ThemeService.loadJsonSkins();
      });
      await tester.pumpAndSettle();
      expect(failedStoreReads, greaterThan(0));
      expect(find.text('Loading skins…'), findsNothing);
      expect(ThemeService.isCatalogLoaded, isFalse);
      expect(
        ThemeService.getSkinConfiguration(selected.skin).skin.id,
        'community.recovery_saved',
        reason: 'The last validated selection must not become Helio fallback',
      );
      expect(ThemeService.skinById('community.recovery_unused'), isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());

      failStoreRead = false;
      await tester.runAsync(() async {
        await tester.pumpWidget(settings());
        expect(find.text('Loading skins…'), findsOneWidget);
        await ThemeService.loadJsonSkins();
      });
      await tester.pumpAndSettle();
      expect(find.text('Loading skins…'), findsNothing);
      expect(ThemeService.isCatalogLoaded, isTrue);
      expect(ThemeService.skinById('community.recovery_unused'), isNotNull);
      expect(SkinPackageService.instance.installed, hasLength(2));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppSettings.preferencesKey), saved);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.runAsync(() async {
        await installer.remove('community.recovery_unused');
        await ThemeService.loadJsonSkins();
      });
      expect(ThemeService.skinById('community.recovery_unused'), isNull);
      expect(ThemeService.isCatalogLoaded, isTrue);
    },
  );
}
